import {onMessagePublished} from "firebase-functions/v2/pubsub";
import {fetchPlaySubscription} from "./lib/playDeveloperApi";
import {upsertEntitlement} from "./lib/entitlements";
import {googlePlayServiceAccountJson, androidPackageName} from "./lib/secrets";

interface PlaySubscriptionNotification {
  version: string;
  notificationType: number;
  purchaseToken: string;
  subscriptionId: string;
}

interface PlayRtdnMessage {
  subscriptionNotification?: PlaySubscriptionNotification;
  testNotification?: unknown;
}

/**
 * Triggered by Google Play's Real-time Developer Notifications, published
 * to the Pub/Sub topic configured in Play Console. Only Play (and anyone
 * you've granted publish rights on that topic) can deliver messages here —
 * unlike the Apple webhook this isn't a public HTTP endpoint, so there's no
 * forgery surface to worry about. We still re-verify against the Play
 * Developer API ourselves rather than trusting the notification's own
 * fields beyond "something changed for this token".
 */
export const playRtdn = onMessagePublished(
  {
    topic: "play-rtdn", // must match the topic set in Play Console
    secrets: [googlePlayServiceAccountJson, androidPackageName],
    region: "southamerica-east1",
  },
  async (event) => {
    const message = event.data.message.json as PlayRtdnMessage;
    const notification = message.subscriptionNotification;
    if (!notification) return; // testNotification or unrelated payload

    const info = await fetchPlaySubscription(
      googlePlayServiceAccountJson.value(),
      androidPackageName.value(),
      notification.subscriptionId,
      notification.purchaseToken
    );

    await upsertEntitlement({
      entitlementId: `android_${info.originalPurchaseToken}`,
      productId: info.productId,
      expiresAt: info.expiresDate,
      isActive: info.isActive,
    });
  }
);
