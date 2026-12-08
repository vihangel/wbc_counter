import 'package:wbc_counter/generated/l10n.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:wbc_counter/core/legal_links.dart';
import 'package:wbc_counter/core/subscription/credits_status_notifier.dart';
import 'package:wbc_counter/core/subscription/subscription_products.dart';
import 'package:wbc_counter/repositories/purchase_repository.dart';

class PaywallPage extends StatefulWidget {
  const PaywallPage({super.key});

  @override
  State<PaywallPage> createState() => _PaywallPageState();
}

class _PaywallPageState extends State<PaywallPage> {
  final _purchases = PurchaseRepository();
  Map<String, ProductDetails> _products = {};
  bool _isLoading = true;
  bool _isBusy = false;
  bool _failedToLoad = false;

  @override
  void initState() {
    super.initState();
    _purchases.onError = (message) {
      debugPrint(message);
      _showPurchaseError((s) => s.purchaseFailed);
    };
    _purchases.onValidated = () {
      if (!mounted) return;
      setState(() => _isBusy = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(S.of(context).subscriptionConfirmed)),
      );
    };
    _purchases.start();
    _loadProducts();
  }

  Future<void> _loadProducts() async {
    try {
      final products = await _purchases.queryProducts();
      if (!mounted) return;
      setState(() {
        _products = products;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      debugPrint(e.toString());
      setState(() {
        _failedToLoad = true;
        _isLoading = false;
      });
    }
  }

  @override
  void dispose() {
    _purchases.dispose();
    super.dispose();
  }

  Future<void> _buy(String productId) async {
    final product = _products[productId];
    if (product == null) return;
    setState(() => _isBusy = true);
    try {
      await _purchases.buy(product);
    } catch (_) {
      _showPurchaseError((s) => s.purchaseFailed);
    }
  }

  Future<void> _restore() async {
    setState(() => _isBusy = true);
    try {
      await _purchases.restore();
    } catch (_) {
      _showPurchaseError((s) => s.restorePurchasesFailed);
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  void _showPurchaseError(String Function(S) message) {
    if (!mounted) return;
    setState(() => _isBusy = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message(S.of(context)))),
    );
  }

  Future<void> _open(String url) =>
      launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);

  String _planName(String? productId) =>
      (productId?.startsWith('wbc_pro') ?? false) ? 'Pro' : 'Plus';

  @override
  Widget build(BuildContext context) {
    final credits = context.watch<CreditsStatusNotifier>().status;

    return Scaffold(
      appBar: AppBar(title: Text(S.of(context).mySubscription)),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _failedToLoad
              ? Center(child: Text(S.of(context).plansLoadFailed))
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    if (credits.isSubscriber)
                      Card(
                        color: Colors.deepPurple.shade50,
                        child: ListTile(
                          leading: const Icon(Icons.check_circle,
                              color: Colors.deepPurple),
                          title: Text(S
                              .of(context)
                              .activePlan(_planName(credits.planProductId))),
                          subtitle: Text(S
                              .of(context)
                              .availableCredits(credits.creditsRemaining)),
                        ),
                      )
                    else
                      Card(
                        child: ListTile(
                          title: Text(S
                              .of(context)
                              .freeCreditsRemaining(credits.creditsRemaining)),
                          subtitle: Text(S.of(context).freePlanAllowance),
                        ),
                      ),
                    const SizedBox(height: 16),
                    if (_products.isEmpty) Text(S.of(context).plansUnavailable),
                    _PlanCard(
                      title: 'Plus',
                      description: S.of(context).planAllowance(40),
                      monthly: _products[SubscriptionProducts.plusMonthly],
                      yearly: _products[SubscriptionProducts.plusYearly],
                      isBusy: _isBusy,
                      onBuy: _buy,
                    ),
                    const SizedBox(height: 12),
                    _PlanCard(
                      title: 'Pro',
                      description: S.of(context).planAllowance(120),
                      monthly: _products[SubscriptionProducts.proMonthly],
                      yearly: _products[SubscriptionProducts.proYearly],
                      isBusy: _isBusy,
                      onBuy: _buy,
                    ),
                    const SizedBox(height: 24),
                    TextButton(
                      onPressed: _isBusy ? null : _restore,
                      child: Text(S.of(context).restorePurchases),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      S.of(context).subscriptionDisclosure,
                      style: const TextStyle(fontSize: 12, color: Colors.grey),
                      textAlign: TextAlign.center,
                    ),
                    Wrap(
                      alignment: WrapAlignment.center,
                      children: [
                        TextButton(
                          onPressed: () => _open(LegalLinks.privacyPolicy),
                          child: Text(S.of(context).privacyPolicyLabel),
                        ),
                        if (defaultTargetPlatform == TargetPlatform.iOS)
                          TextButton(
                            onPressed: () => _open(LegalLinks.appleTerms),
                            child: Text(S.of(context).termsOfUse),
                          ),
                      ],
                    ),
                    Text(
                      S.of(context).aiEducationalDisclaimer,
                      style: const TextStyle(fontSize: 12, color: Colors.grey),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
    );
  }
}

class _PlanCard extends StatelessWidget {
  final String title;
  final String description;
  final ProductDetails? monthly;
  final ProductDetails? yearly;
  final bool isBusy;
  final void Function(String productId) onBuy;

  const _PlanCard({
    required this.title,
    required this.description,
    required this.monthly,
    required this.yearly,
    required this.isBusy,
    required this.onBuy,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title,
                style:
                    const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            Text(description),
            const SizedBox(height: 12),
            Row(
              children: [
                if (monthly != null)
                  Expanded(
                    child: OutlinedButton(
                      onPressed: isBusy ? null : () => onBuy(monthly!.id),
                      child: Text(S.of(context).monthlyPrice(monthly!.price)),
                    ),
                  ),
                if (monthly != null && yearly != null) const SizedBox(width: 8),
                if (yearly != null)
                  Expanded(
                    child: ElevatedButton(
                      onPressed: isBusy ? null : () => onBuy(yearly!.id),
                      child: Text(S.of(context).yearlyPrice(yearly!.price)),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
