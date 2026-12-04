/** Credits granted per billing period, regardless of monthly/yearly billing
 * (yearly subscribers still get topped up monthly by the
 * reset-monthly-credits function) — keeps both billing frequencies on the
 * same credit cadence instead of front-loading a year of credits. */
export const PRODUCT_MONTHLY_CREDITS: Record<string, number> = {
  wbc_plus_monthly: 40,
  wbc_plus_yearly: 40,
  wbc_pro_monthly: 120,
  wbc_pro_yearly: 120,
};

export function creditsForProduct(productId: string): number {
  return PRODUCT_MONTHLY_CREDITS[productId] ?? 0;
}

export function isKnownProduct(productId: string): boolean {
  return Object.hasOwn(PRODUCT_MONTHLY_CREDITS, productId);
}
