import {onCall, HttpsError} from "firebase-functions/v2/https";
import {fetchAppleSubscription} from "./lib/appStoreServerApi";
import {fetchPlaySubscription} from "./lib/playDeveloperApi";
import {upsertEntitlement} from "./lib/entitlements";
import {isKnownProduct} from "./lib/products";
import {
  appleIssuerId,
  appleKeyId,
  applePrivateKey,
  appleBundleId,
  googlePlayServiceAccountJson,
  androidPackageName,
} from "./lib/secrets";

interface ValidatePurchaseRequest {
  platform: "ios" | "android";
  productId: string;
  /** iOS: the StoreKit2 transaction id. Android: the purchase token. */
  purchaseIdentifier: string;
}

export const validatePurchase = onCall(
  {
    secrets: [
      appleIssuerId,
      appleKeyId,
      applePrivateKey,
      appleBundleId,
      googlePlayServiceAccountJson,
      androidPackageName,
    ],
    region: "southamerica-east1",
  },
  async (request) => {
    const uid = request.auth?.uid;
    if (!uid) {
      throw new HttpsError("unauthenticated", "Login anônimo necessário.");
    }

    const {platform, productId, purchaseIdentifier} =
      (request.data as ValidatePurchaseRequest) ?? {};
    if (!platform || !productId || !purchaseIdentifier) {
      throw new HttpsError("invalid-argument", "Dados de compra incompletos.");
    }
    if (!isKnownProduct(productId)) {
      throw new HttpsError("invalid-argument", `Produto desconhecido: ${productId}`);
    }

    if (platform === "ios") {
      const info = await fetchAppleSubscription(
        {
          issuerId: appleIssuerId.value(),
          keyId: appleKeyId.value(),
          privateKey: applePrivateKey.value(),
          bundleId: appleBundleId.value(),
        },
        purchaseIdentifier
      );

      await upsertEntitlement({
        uid,
        entitlementId: `ios_${info.originalTransactionId}`,
        productId: info.productId,
        expiresAt: info.expiresDate,
        isActive: info.isActive,
      });
    } else {
      const info = await fetchPlaySubscription(
        googlePlayServiceAccountJson.value(),
        androidPackageName.value(),
        productId,
        purchaseIdentifier
      );

      await upsertEntitlement({
        uid,
        entitlementId: `android_${info.originalPurchaseToken}`,
        productId: info.productId,
        expiresAt: info.expiresDate,
        isActive: info.isActive,
      });
    }

    return {ok: true};
  }
);
