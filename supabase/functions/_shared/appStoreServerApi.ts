import jwt from "npm:jsonwebtoken@9";

interface AppleCredentials {
  issuerId: string;
  keyId: string;
  privateKey: string;
  bundleId: string;
}

export interface AppleSubscriptionInfo {
  originalTransactionId: string;
  productId: string;
  expiresDate: Date;
  isActive: boolean;
}

function signAppStoreJwt(creds: AppleCredentials): string {
  return jwt.sign({bid: creds.bundleId}, creds.privateKey, {
    algorithm: "ES256",
    expiresIn: "5m",
    issuer: creds.issuerId,
    audience: "appstoreconnect-v1",
    keyid: creds.keyId,
  });
}

async function callTransactionInfo(
  baseUrl: string,
  transactionId: string,
  token: string
): Promise<{signedTransactionInfo: string} | null> {
  const res = await fetch(`${baseUrl}/inApps/v1/transactions/${transactionId}`, {
    headers: {Authorization: `Bearer ${token}`},
  });
  if (res.status === 404) return null;
  if (!res.ok) {
    throw new Error(`App Store Server API error ${res.status}: ${await res.text()}`);
  }
  return (await res.json()) as {signedTransactionInfo: string};
}

/** Decodes the payload of an unverified JWS without checking its signature.
 * Safe here because we fetched it ourselves, over TLS, directly from Apple
 * using our own signed auth JWT — the outbound call is the trust boundary,
 * this just reads the payload out of the response. */
function decodeUnverifiedJwsPayload(jws: string): Record<string, unknown> {
  const payload = jws.split(".")[1];
  return JSON.parse(atob(payload.replace(/-/g, "+").replace(/_/g, "/")));
}

/**
 * Looks up a transaction's current subscription status via the App Store
 * Server API, trying production first and falling back to the sandbox
 * environment (Apple returns 404 on the wrong environment).
 */
export async function fetchAppleSubscription(
  creds: AppleCredentials,
  transactionId: string
): Promise<AppleSubscriptionInfo> {
  const token = signAppStoreJwt(creds);

  for (const baseUrl of [
    "https://api.storekit.itunes.apple.com",
    "https://api.storekit-sandbox.itunes.apple.com",
  ]) {
    const result = await callTransactionInfo(baseUrl, transactionId, token);
    if (!result) continue;

    const payload = decodeUnverifiedJwsPayload(result.signedTransactionInfo);
    const expiresMs = payload.expiresDate as number | undefined;
    const expiresDate = expiresMs ? new Date(expiresMs) : new Date(0);

    return {
      originalTransactionId: String(payload.originalTransactionId),
      productId: String(payload.productId),
      expiresDate,
      isActive: expiresDate.getTime() > Date.now(),
    };
  }

  throw new Error(
    `Transaction ${transactionId} not found in production or sandbox App Store Server API`
  );
}
