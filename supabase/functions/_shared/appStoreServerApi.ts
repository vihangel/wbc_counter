import {importPKCS8, SignJWT} from "npm:jose@5";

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

// jose uses Web Crypto; jsonwebtoken rejects P-256 keys on the Edge runtime.
async function signAppStoreJwt(creds: AppleCredentials): Promise<string> {
  const key = await importPKCS8(creds.privateKey, "ES256");
  return await new SignJWT({bid: creds.bundleId})
    .setProtectedHeader({alg: "ES256", kid: creds.keyId, typ: "JWT"})
    .setIssuer(creds.issuerId)
    .setAudience("appstoreconnect-v1")
    .setIssuedAt()
    .setExpirationTime("5m")
    .sign(key);
}

async function callTransactionInfo(
  baseUrl: string,
  transactionId: string,
  token: string
): Promise<{signedTransactionInfo: string} | null> {
  const res = await fetch(`${baseUrl}/inApps/v1/transactions/${encodeURIComponent(transactionId)}`, {
    headers: {Authorization: `Bearer ${token}`},
  });
  // Production answers 401 until the app has a released purchase, which would
  // otherwise stop App Review's sandbox purchases from being checked.
  if (res.status === 404 ||
      (res.status === 401 && !baseUrl.includes("sandbox"))) {
    if (res.status === 401) console.warn("App Store production returned 401");
    return null;
  }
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
  const token = await signAppStoreJwt(creds);

  for (const baseUrl of [
    "https://api.storekit.apple.com",
    "https://api.storekit-sandbox.apple.com",
  ]) {
    const result = await callTransactionInfo(baseUrl, transactionId, token);
    if (!result) continue;

    const payload = decodeUnverifiedJwsPayload(result.signedTransactionInfo);
    const originalTransactionId = String(payload.originalTransactionId);
    if (payload.bundleId !== creds.bundleId || !/^\d+$/.test(originalTransactionId)) {
      throw new Error("App Store transaction mismatch");
    }

    const response = await fetch(
      `${baseUrl}/inApps/v1/subscriptions/${originalTransactionId}`,
      {headers: {Authorization: `Bearer ${token}`}, signal: AbortSignal.timeout(15_000)},
    );
    if (!response.ok) throw new Error(`App Store subscription status ${response.status}`);
    const body = await response.json() as {
      data: {lastTransactions: {
        originalTransactionId: string;
        status: number;
        signedTransactionInfo: string;
        signedRenewalInfo?: string;
      }[]}[];
    };
    const current = body.data.flatMap((group) => group.lastTransactions)
      .find((item) => item.originalTransactionId === originalTransactionId);
    if (!current) throw new Error("App Store subscription not found");

    const transaction = decodeUnverifiedJwsPayload(current.signedTransactionInfo);
    const renewal = current.status === 4 && current.signedRenewalInfo
      ? decodeUnverifiedJwsPayload(current.signedRenewalInfo)
      : null;
    const expiresDate = new Date(Number(renewal?.gracePeriodExpiresDate ?? transaction.expiresDate ?? 0));

    return {
      originalTransactionId,
      productId: String(transaction.productId),
      expiresDate,
      isActive: (current.status === 1 || current.status === 4) &&
        expiresDate.getTime() > Date.now(),
    };
  }

  throw new Error(
    `Transaction ${transactionId} not found in production or sandbox App Store Server API`
  );
}
