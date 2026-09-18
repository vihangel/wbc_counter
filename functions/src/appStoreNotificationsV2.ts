import {onRequest} from "firebase-functions/v2/https";
import {fetchAppleSubscription} from "./lib/appStoreServerApi";
import {upsertEntitlement} from "./lib/entitlements";
import {
  appleIssuerId,
  appleKeyId,
  applePrivateKey,
  appleBundleId,
} from "./lib/secrets";

interface AppleNotificationPayload {
  signedPayload?: string;
}

/** Decodes a JWS payload without verifying its signature. Safe here ONLY
 * because we never trust anything from it directly — we just pull out the
 * transaction id and then re-verify by calling Apple's own App Store
 * Server API ourselves (see fetchAppleSubscription), so a forged payload
 * can at worst point us at a real transaction id we re-check with Apple,
 * never at an entitlement we didn't already create through an authenticated
 * validatePurchase call. */
function decodeUnverifiedJwsPayload(jws: string): Record<string, unknown> {
  const payload = jws.split(".")[1];
  return JSON.parse(Buffer.from(payload, "base64url").toString("utf8"));
}

export const appStoreNotificationsV2 = onRequest(
  {
    secrets: [appleIssuerId, appleKeyId, applePrivateKey, appleBundleId],
    region: "southamerica-east1",
  },
  async (req, res) => {
    try {
      const body = req.body as AppleNotificationPayload;
      if (!body.signedPayload) {
        res.status(400).send("missing signedPayload");
        return;
      }

      const notification = decodeUnverifiedJwsPayload(body.signedPayload);
      const data = notification.data as
        | {signedTransactionInfo?: string}
        | undefined;
      if (!data?.signedTransactionInfo) {
        res.status(200).send("ignored: no transaction info");
        return;
      }

      const transactionPayload = decodeUnverifiedJwsPayload(
        data.signedTransactionInfo
      );
      const transactionId = String(transactionPayload.transactionId ?? "");
      if (!transactionId) {
        res.status(200).send("ignored: no transaction id");
        return;
      }

      // Re-verify authoritatively with Apple instead of trusting the
      // webhook body's own claims about status/expiry.
      const info = await fetchAppleSubscription(
        {
          issuerId: appleIssuerId.value(),
          keyId: appleKeyId.value(),
          privateKey: applePrivateKey.value(),
          bundleId: appleBundleId.value(),
        },
        transactionId
      );

      await upsertEntitlement({
        entitlementId: `ios_${info.originalTransactionId}`,
        productId: info.productId,
        expiresAt: info.expiresDate,
        isActive: info.isActive,
      });

      res.status(200).send("ok");
    } catch (e) {
      console.error("appStoreNotificationsV2 failed", e);
      // 200 so Apple doesn't hammer retries for an error on our side that a
      // retry won't fix; the entitlement will self-correct on the next
      // validatePurchase call or notification.
      res.status(200).send("error logged");
    }
  }
);
