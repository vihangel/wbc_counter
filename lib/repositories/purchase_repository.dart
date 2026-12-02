import 'dart:async';
import 'dart:io';

import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:wbc_counter/core/subscription/subscription_products.dart';
import 'package:wbc_counter/repositories/auth_repository.dart';

/// Wraps `in_app_purchase` (store purchase flow) + the `validate-purchase`
/// Edge Function (server-side receipt verification that actually grants
/// the entitlement — the client-side purchase result is never trusted on
/// its own, see supabase/functions/validate-purchase/index.ts).
class PurchaseRepository {
  final _iap = InAppPurchase.instance;
  final _client = Supabase.instance.client;
  StreamSubscription<List<PurchaseDetails>>? _subscription;

  void Function(String message)? onError;
  void Function()? onValidated;

  void start() {
    _subscription = _iap.purchaseStream.listen(
      _handlePurchaseUpdates,
      onError: (Object e) => onError?.call(e.toString()),
    );
  }

  void dispose() {
    _subscription?.cancel();
  }

  Future<Map<String, ProductDetails>> queryProducts() async {
    final response = await _iap.queryProductDetails(SubscriptionProducts.all);
    return {for (final p in response.productDetails) p.id: p};
  }

  Future<void> buy(ProductDetails product) async {
    await AuthRepository().ensureSignedIn();
    final purchaseParam = PurchaseParam(productDetails: product);
    await _iap.buyNonConsumable(purchaseParam: purchaseParam);
  }

  Future<void> restore() async {
    await AuthRepository().ensureSignedIn();
    await _iap.restorePurchases();
  }

  Future<void> _handlePurchaseUpdates(List<PurchaseDetails> purchases) async {
    for (final purchase in purchases) {
      if (purchase.status == PurchaseStatus.pending) continue;

      if (purchase.status == PurchaseStatus.error) {
        onError?.call(purchase.error?.message ?? 'Falha na compra.');
        if (purchase.pendingCompletePurchase) {
          await _iap.completePurchase(purchase);
        }
        continue;
      }

      if (purchase.status == PurchaseStatus.purchased ||
          purchase.status == PurchaseStatus.restored) {
        try {
          await _validate(purchase);
          onValidated?.call();
        } catch (e) {
          onError?.call('Falha ao validar a compra. Tente restaurá-la.');
          continue;
        }
      }

      if (purchase.pendingCompletePurchase) {
        await _iap.completePurchase(purchase);
      }
    }
  }

  Future<void> _validate(PurchaseDetails purchase) async {
    final purchaseIdentifier = Platform.isIOS
        ? purchase.purchaseID
        : purchase.verificationData.serverVerificationData;

    await _client.functions.invoke(
      'validate-purchase',
      body: {
        'platform': Platform.isIOS ? 'ios' : 'android',
        'productId': purchase.productID,
        'purchaseIdentifier': purchaseIdentifier,
      },
    );
  }
}
