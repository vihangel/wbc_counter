import type {SupabaseClient} from "npm:@supabase/supabase-js@2";
import {creditsForProduct} from "./products.ts";

interface UpsertEntitlementParams {
  /** Omitted when called from a store webhook (app-store-notifications-v2 /
   * play-rtdn), which only knows the transaction id, not which app
   * install/user it belongs to — the entitlement row was already linked to
   * its owner by the original validate-purchase call, so the webhook just
   * refreshes status/expiry on the existing row. */
  userId?: string;
  /** e.g. `ios_<originalTransactionId>` or `android_<purchaseToken>` — stable across reinstalls/devices, see the schema migration and the plan doc. */
  entitlementId: string;
  productId: string;
  expiresAt: Date;
  isActive: boolean;
}

/**
 * Creates or refreshes an entitlement row's status/expiry from a store
 * validation (purchase, restore, or renewal/cancel webhook). Does NOT
 * grant this period's credits except on first creation — recurring
 * monthly top-ups (for both monthly and yearly plans) are handled
 * uniformly by the scheduled reset-monthly-credits function based on each
 * entitlement's own `credits_reset_at` anchor, decoupled from store events.
 */
export async function upsertEntitlement(
  db: SupabaseClient,
  params: UpsertEntitlementParams
): Promise<void> {
  const status = params.isActive ? "active" : "expired";

  const {data: existing, error: selectError} = await db
    .from("wbc_entitlements")
    .select("id")
    .eq("id", params.entitlementId)
    .maybeSingle();
  if (selectError) throw selectError;

  if (!existing) {
    if (!params.userId) return;
    const {error} = await db.from("wbc_entitlements").upsert({
      id: params.entitlementId,
      status,
      product_id: params.productId,
      expires_at: params.expiresAt.toISOString(),
      credits_remaining: params.isActive
        ? creditsForProduct(params.productId)
        : 0,
      credits_reset_at: addOneMonth(new Date()).toISOString(),
      last_validated_at: new Date().toISOString(),
    }, {onConflict: "id", ignoreDuplicates: true});
    if (error) throw error;
  } else {
    const {error} = await db
      .from("wbc_entitlements")
      .update({
        status,
        product_id: params.productId,
        expires_at: params.expiresAt.toISOString(),
        last_validated_at: new Date().toISOString(),
      })
      .eq("id", params.entitlementId);
    if (error) throw error;
  }

  if (params.userId) {
    const {error} = await db
      .from("wbc_user_credits")
      .update({entitlement_id: params.entitlementId})
      .eq("user_id", params.userId);
    if (error) throw error;
  }
}

export function addOneMonth(from: Date): Date {
  const d = new Date(from);
  d.setMonth(d.getMonth() + 1);
  return d;
}
