import {supabaseAdmin} from "../_shared/supabaseAdmin.ts";
import {fetchPlaySubscription} from "../_shared/playDeveloperApi.ts";
import {upsertEntitlement} from "../_shared/entitlements.ts";

interface PlaySubscriptionNotification {
  version: string;
  notificationType: number;
  purchaseToken: string;
  subscriptionId: string;
}

interface PubSubPushBody {
  message: {data: string}; // base64-encoded JSON
}

/**
 * Receives Google Play's Real-time Developer Notifications via a Pub/Sub
 * push subscription pointed at this function's URL (deployed with
 * verify_jwt=false — it's a public webhook, not an app user). We still
 * re-verify against the Play Developer API ourselves rather than trusting
 * the notification's own fields beyond "something changed for this token".
 */
Deno.serve(async (req) => {
  try {
    const body = (await req.json()) as PubSubPushBody;
    const decoded = JSON.parse(atob(body.message.data)) as {
      subscriptionNotification?: PlaySubscriptionNotification;
      testNotification?: unknown;
    };

    const notification = decoded.subscriptionNotification;
    if (!notification) return new Response("ignored", {status: 200});

    const info = await fetchPlaySubscription(
      Deno.env.get("GOOGLE_PLAY_SERVICE_ACCOUNT_JSON")!,
      Deno.env.get("ANDROID_PACKAGE_NAME")!,
      notification.subscriptionId,
      notification.purchaseToken
    );

    await upsertEntitlement(supabaseAdmin(), {
      entitlementId: `android_${info.originalPurchaseToken}`,
      productId: info.productId,
      expiresAt: info.expiresDate,
      isActive: info.isActive,
    });

    return new Response("ok", {status: 200});
  } catch (e) {
    console.error("play-rtdn failed", e);
    return new Response("error logged", {status: 200});
  }
});
