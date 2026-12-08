/// Product ids as registered in App Store Connect / Play Console. Must
/// match functions/src/lib/products.ts exactly.
class SubscriptionProducts {
  SubscriptionProducts._();

  static const plusMonthly = 'wbc_plus_monthly';
  static const plusYearly = 'wbc_plus_yearly';
  static const proMonthly = 'wbc_pro_monthly';
  static const proYearly = 'wbc_pro_yearly';

  static const all = {plusMonthly, plusYearly, proMonthly, proYearly};
}
