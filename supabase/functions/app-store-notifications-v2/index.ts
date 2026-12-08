import {supabaseAdmin} from "../_shared/supabaseAdmin.ts";
import {fetchAppleSubscription} from "../_shared/appStoreServerApi.ts";
import {upsertEntitlement} from "../_shared/entitlements.ts";

/** Decodes a JWS payload without verifying its signature. Safe here ONLY
 * because we never trust anything from it directly — we just pull out the
 * transaction id and then re-verify by calling Apple's own App Store
 * Server API ourselves (see fetchAppleSubscription), so a forged payload
 * can at worst point us at a real transaction id we re-check with Apple,
 * never at an entitlement we didn't already create through an authenticated
 * validate-purchase call. This function is deployed with verify_jwt=false
 * (it's a public webhook Apple calls directly, not an app user). */
function decodeUnverifiedJwsPayload(jws: string): Record<string, unknown> {
  const payload = jws.split(".")[1];
  return JSON.parse(atob(payload.replace(/-/g, "+").replace(/_/g, "/")));
}

Deno.serve(async (req) => {
  try {
    const body = await req.json();
    if (!body.signedPayload) {
      return new Response("missing signedPayload", {status: 400});
    }

    const notification = decodeUnverifiedJwsPayload(body.signedPayload);
    const data = notification.data as
      | {signedTransactionInfo?: string}
      | undefined;
    if (!data?.signedTransactionInfo) {
      return new Response("ignored: no transaction info", {status: 200});
    }

    const transactionPayload = decodeUnverifiedJwsPayload(
      data.signedTransactionInfo
    );
    const transactionId = String(transactionPayload.transactionId ?? "");
    if (!transactionId) {
      return new Response("ignored: no transaction id", {status: 200});
    }

    const info = await fetchAppleSubscription(
      {
        issuerId: Deno.env.get("APPLE_ISSUER_ID")!,
        keyId: Deno.env.get("APPLE_KEY_ID")!,
        privateKey: Deno.env.get("APPLE_PRIVATE_KEY")!,
        bundleId: Deno.env.get("APPLE_BUNDLE_ID")!,
      },
      transactionId
    );

    await upsertEntitlement(supabaseAdmin(), {
      entitlementId: `ios_${info.originalTransactionId}`,
      productId: info.productId,
      expiresAt: info.expiresDate,
      isActive: info.isActive,
    });

    return new Response("ok", {status: 200});
  } catch (e) {
    console.error("app-store-notifications-v2 failed", e);
    // 200 so Apple doesn't hammer retries for an error on our side that a
    // retry won't fix; the entitlement self-corrects on the next
    // validate-purchase call or notification.
    return new Response("error logged", {status: 200});
  }
});
