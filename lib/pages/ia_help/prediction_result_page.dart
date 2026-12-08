import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:provider/provider.dart';
import 'package:wbc_counter/repositories/reward_repository.dart';
import 'package:wbc_counter/core/ad_constants.dart';
import 'package:wbc_counter/core/subscription/credits_status_notifier.dart';
import 'package:wbc_counter/generated/l10n.dart';
import 'package:wbc_counter/models/predicition_model.dart';
import 'package:wbc_counter/pages/ia_help/widget/prediction_widget.dart';

class ResultsPage extends StatefulWidget {
  final Uint8List imageData;
  final List<Prediction> predictions;

  const ResultsPage(
      {super.key, required this.imageData, required this.predictions});

  @override
  State<ResultsPage> createState() => _ResultsPageState();
}

class _ResultsPageState extends State<ResultsPage> {
  BannerAd? _bannerAd;

  bool _isBannerAdLoaded = false;

  @override
  void initState() {
    super.initState();
    loadBannerAd();
  }

  @override
  void dispose() {
    _bannerAd?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(S.of(context).analysisResults),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Image.memory(widget.imageData,
                height: 200, width: double.infinity, fit: BoxFit.cover),
            const SizedBox(height: 16),
            Text(
              S.of(context).experimentalFeature,
              style: const TextStyle(
                color: Colors.red,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            Expanded(
              child: widget.predictions.isEmpty
                  ? Center(
                      child: Text(Localizations.localeOf(context)
                                  .languageCode ==
                              'pt'
                          ? 'Nenhuma célula pôde ser identificada nesta imagem.'
                          : 'No cells could be identified in this image.'),
                    )
                  : ListView.builder(
                      itemCount: widget.predictions.length,
                      itemBuilder: (context, index) {
                        return PredictionWidget(
                            prediction: widget.predictions[index]);
                      },
                    ),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.of(context).pop();
                Navigator.of(context).pop();
              },
              child: Text(S.of(context).backToMenu,
                  style: const TextStyle(color: Colors.white)),
            ),
            if (_isBannerAdLoaded)
              SizedBox(
                height: _bannerAd!.size.height.toDouble(),
                width: _bannerAd!.size.width.toDouble(),
                child: AdWidget(ad: _bannerAd!),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> loadBannerAd() async {
    if (!await RewardRepository().canRequestAds() || !mounted) return;
    if (context.read<CreditsStatusNotifier>().status.isSubscriber) return;
    _bannerAd = BannerAd(
      adUnitId: AdConstants.bannerAdUnitId,
      size: AdSize.banner,
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: (Ad ad) {
          if (!mounted) return;
          setState(() {
            _isBannerAdLoaded = true;
          });
        },
        onAdFailedToLoad: (Ad ad, LoadAdError error) {
          ad.dispose();
          debugPrint('Ad failed to load: $error');
        },
      ),
    )..load();
  }
}
