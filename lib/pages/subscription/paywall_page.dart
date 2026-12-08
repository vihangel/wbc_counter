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
  String? _error;

  @override
  void initState() {
    super.initState();
    _purchases.onError = (message) {
      if (!mounted) return;
      setState(() => _isBusy = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    };
    _purchases.onValidated = () {
      if (!mounted) return;
      setState(() => _isBusy = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Assinatura confirmada!')),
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
      setState(() {
        _error = 'Não foi possível carregar os planos: $e';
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
      _purchases.onError?.call('Não foi possível iniciar a compra.');
    }
  }

  Future<void> _restore() async {
    setState(() => _isBusy = true);
    try {
      await _purchases.restore();
    } catch (_) {
      _purchases.onError?.call('Não foi possível restaurar as compras.');
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _open(String url) =>
      launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);

  String _planName(String? productId) =>
      (productId?.startsWith('wbc_pro') ?? false) ? 'Pro' : 'Plus';

  @override
  Widget build(BuildContext context) {
    final credits = context.watch<CreditsStatusNotifier>().status;

    return Scaffold(
      appBar: AppBar(title: const Text('Minha assinatura')),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(child: Text(_error!))
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    if (credits.isSubscriber)
                      Card(
                        color: Colors.deepPurple.shade50,
                        child: ListTile(
                          leading: const Icon(Icons.check_circle,
                              color: Colors.deepPurple),
                          title: Text(
                              'Plano ativo: ${_planName(credits.planProductId)}'),
                          subtitle: Text(
                              '${credits.creditsRemaining} créditos disponíveis neste período'),
                        ),
                      )
                    else
                      Card(
                        child: ListTile(
                          title: Text(
                              '${credits.creditsRemaining} créditos gratuitos restantes'),
                          subtitle: const Text(
                              'O plano gratuito inclui 3 créditos por mês'),
                        ),
                      ),
                    const SizedBox(height: 16),
                    if (_products.isEmpty)
                      const Text('Planos indisponíveis nesta loja no momento.'),
                    _PlanCard(
                      title: 'Plus',
                      description: '40 créditos por mês, sem anúncios',
                      monthly: _products[SubscriptionProducts.plusMonthly],
                      yearly: _products[SubscriptionProducts.plusYearly],
                      isBusy: _isBusy,
                      onBuy: _buy,
                    ),
                    const SizedBox(height: 12),
                    _PlanCard(
                      title: 'Pro',
                      description: '120 créditos por mês, sem anúncios',
                      monthly: _products[SubscriptionProducts.proMonthly],
                      yearly: _products[SubscriptionProducts.proYearly],
                      isBusy: _isBusy,
                      onBuy: _buy,
                    ),
                    const SizedBox(height: 24),
                    TextButton(
                      onPressed: _isBusy ? null : _restore,
                      child: const Text('Restaurar compras'),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Cada análise de foto usa 1 crédito e cada análise de laudo usa 2. '
                      'A assinatura renova automaticamente pelo mesmo valor até ser cancelada. '
                      'Cancele quando quiser nas assinaturas da sua conta na loja, até 24 horas antes da renovação.',
                      style: TextStyle(fontSize: 12, color: Colors.grey),
                      textAlign: TextAlign.center,
                    ),
                    Wrap(
                      alignment: WrapAlignment.center,
                      children: [
                        TextButton(
                          onPressed: () => _open(LegalLinks.privacyPolicy),
                          child: const Text('Política de privacidade'),
                        ),
                        if (defaultTargetPlatform == TargetPlatform.iOS)
                          TextButton(
                            onPressed: () => _open(LegalLinks.appleTerms),
                            child: const Text('Termos de uso'),
                          ),
                      ],
                    ),
                    const Text(
                      'A análise por IA é educacional e não substitui o laudo de um profissional.',
                      style: TextStyle(fontSize: 12, color: Colors.grey),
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
                      child: Text('${monthly!.price}/mês'),
                    ),
                  ),
                if (monthly != null && yearly != null) const SizedBox(width: 8),
                if (yearly != null)
                  Expanded(
                    child: ElevatedButton(
                      onPressed: isBusy ? null : () => onBuy(yearly!.id),
                      child: Text('${yearly!.price}/ano'),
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
