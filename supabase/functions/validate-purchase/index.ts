import {corsHeaders, jsonResponse} from "../_shared/cors.ts";
import {supabaseAdmin, getCallerUid} from "../_shared/supabaseAdmin.ts";
import {fetchAppleSubscription} from "../_shared/appStoreServerApi.ts";
import {fetchPlaySubscription} from "../_shared/playDeveloperApi.ts";
import {upsertEntitlement} from "../_shared/entitlements.ts";
import {isKnownProduct} from "../_shared/products.ts";

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", {headers: corsHeaders});
  }

  const uid = await getCallerUid(req);
  if (!uid) return jsonResponse({error: "Login anônimo necessário."}, 401);

  const {platform, productId, purchaseIdentifier} = await req.json();
  if (!platform || !productId || !purchaseIdentifier) {
    return jsonResponse({error: "Dados de compra incompletos."}, 400);
  }
  if (!isKnownProduct(productId)) {
    return jsonResponse({error: `Produto desconhecido: ${productId}`}, 400);
  }

  const db = supabaseAdmin();

  try {
    if (platform === "ios") {
      const info = await fetchAppleSubscription(
        {
          issuerId: Deno.env.get("APPLE_ISSUER_ID")!,
          keyId: Deno.env.get("APPLE_KEY_ID")!,
          privateKey: Deno.env.get("APPLE_PRIVATE_KEY")!,
          bundleId: Deno.env.get("APPLE_BUNDLE_ID")!,
        },
        purchaseIdentifier
      );

      await upsertEntitlement(db, {
        userId: uid,
        entitlementId: `ios_${info.originalTransactionId}`,
        productId: info.productId,
        expiresAt: info.expiresDate,
        isActive: info.isActive,
      });
    } else {
      const info = await fetchPlaySubscription(
        Deno.env.get("GOOGLE_PLAY_SERVICE_ACCOUNT_JSON")!,
        Deno.env.get("ANDROID_PACKAGE_NAME")!,
        productId,
        purchaseIdentifier
      );

      await upsertEntitlement(db, {
        userId: uid,
        entitlementId: `android_${info.originalPurchaseToken}`,
        productId: info.productId,
        expiresAt: info.expiresDate,
        isActive: info.isActive,
      });
    }

    return jsonResponse({ok: true});
  } catch (e) {
    return jsonResponse({error: (e as Error).message}, 500);
  }
});
