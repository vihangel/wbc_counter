import {google} from "npm:googleapis@144";

export interface PlaySubscriptionInfo {
  /** The lineage-stable id for this subscription, used to key the
   * entitlement row so upgrades/downgrades/renewals resolve to the same
   * row (Play links replaced tokens via `linkedPurchaseToken`). */
  originalPurchaseToken: string;
  productId: string;
  expiresDate: Date;
  isActive: boolean;
}

/**
 * Looks up a subscription purchase via the Play Developer API using a
 * service-account key with access to the app in Play Console.
 */
export async function fetchPlaySubscription(
  serviceAccountJson: string,
  packageName: string,
  productId: string,
  purchaseToken: string
): Promise<PlaySubscriptionInfo> {
  const credentials = JSON.parse(serviceAccountJson);
  const auth = new google.auth.GoogleAuth({
    credentials,
    scopes: ["https://www.googleapis.com/auth/androidpublisher"],
  });

  const androidpublisher = google.androidpublisher({version: "v3", auth});

  const res = await androidpublisher.purchases.subscriptionsv2.get({
    packageName,
    token: purchaseToken,
  });

  const data = res.data;
  const lineItem = data.lineItems?.[0];
  const expiresDate = lineItem?.expiryTime
    ? new Date(lineItem.expiryTime)
    : new Date(0);
  if (!lineItem?.productId || lineItem.productId !== productId) {
    throw new Error("Play subscription product mismatch");
  }
  const isActive = expiresDate.getTime() > Date.now() && (
    data.subscriptionState === "SUBSCRIPTION_STATE_ACTIVE" ||
    data.subscriptionState === "SUBSCRIPTION_STATE_IN_GRACE_PERIOD" ||
    data.subscriptionState === "SUBSCRIPTION_STATE_CANCELED");

  return {
    originalPurchaseToken:
      (data as {linkedPurchaseToken?: string}).linkedPurchaseToken ??
      purchaseToken,
    productId: lineItem.productId,
    expiresDate,
    isActive,
  };
}
