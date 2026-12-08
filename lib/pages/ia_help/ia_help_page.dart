import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:wbc_counter/repositories/reward_repository.dart';
import 'package:wbc_counter/core/ad_constants.dart';
import 'package:wbc_counter/core/subscription/credits_status_notifier.dart';
import 'package:wbc_counter/generated/l10n.dart';
import 'package:wbc_counter/pages/ia_help/prediction_result_page.dart';
import 'package:wbc_counter/pages/ia_help/reward_actions.dart';
import 'package:wbc_counter/pages/subscription/paywall_page.dart';
import 'package:wbc_counter/repositories/prediction_repository.dart';

class AiHelpPage extends StatefulWidget {
  const AiHelpPage({super.key});

  @override
  AiHelpPageState createState() => AiHelpPageState();
}

class AiHelpPageState extends State<AiHelpPage> {
  final ImagePicker _picker = ImagePicker();
  final PredictionRepository repository = PredictionRepository();
  bool _isLoading = false;
  BannerAd? _bannerAd;
  bool _isBannerAdLoaded = false;

  Future<void> _pickImage(ImageSource source) async {
    setState(() => _isLoading = true);
    try {
      final pickedFile = await _picker.pickImage(
        source: source,
        maxWidth: 2048,
        maxHeight: 2048,
        imageQuality: 90,
      );
      if (pickedFile == null || !mounted) return;
      final locale = Intl.getCurrentLocale().replaceAll('_', '-');
      final languageCode = locale == 'br' ? 'pt-BR' : locale;
      final isPortuguese = languageCode.split('-').first == 'pt';
      final send = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(isPortuguese
              ? 'Enviar imagem ao Gemini?'
              : 'Send image to Gemini?'),
          content: Text(isPortuguese
              ? 'A imagem será enviada ao Google Gemini para análise educacional. Use somente fotos sem dados que identifiquem pacientes.'
              : 'The image will be sent to Google Gemini for educational analysis. Use only photos without information that identifies patients.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(isPortuguese ? 'Enviar' : 'Send'),
            ),
          ],
        ),
      );
      if (send != true || !mounted) return;
      final bytes = await pickedFile.readAsBytes();
      final extension = pickedFile.name.split('.').last;
      final predictions =
          await repository.fetchPredictions(bytes, extension, languageCode);
      if (!mounted) return;
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (context) => ResultsPage(
            imageData: bytes,
            predictions: predictions,
          ),
        ),
      );
    } on InsufficientImageCredits {
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute(builder: (context) => const PaywallPage()),
      );
    } catch (error) {
      if (mounted) _showErrorDialog(error.toString());
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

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
        title: Text(S.of(context).aiHelpPage),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: ListView(
          children: <Widget>[
            if (_isBannerAdLoaded)
              SizedBox(
                height: _bannerAd!.size.height.toDouble(),
                width: _bannerAd!.size.width.toDouble(),
                child: AdWidget(ad: _bannerAd!),
              ),
            const SizedBox(height: 36),
            Text(
              S.of(context).experimentalFeature,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              textAlign: TextAlign.left,
            ),
            Text(
              S.of(context).dataDisclaimer,
              style: const TextStyle(fontSize: 14),
              textAlign: TextAlign.left,
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed:
                  _isLoading ? null : () => _pickImage(ImageSource.gallery),
              child: Text(
                S.of(context).uploadFromGallery,
                style: const TextStyle(color: Colors.white),
              ),
            ),
            const SizedBox(height: 10),
            ElevatedButton(
              onPressed:
                  _isLoading ? null : () => _pickImage(ImageSource.camera),
              child: Text(
                S.of(context).useCamera,
                style: const TextStyle(color: Colors.white),
              ),
            ),
            if (_isLoading) const Center(child: CircularProgressIndicator()),
            const SizedBox(height: 16),
            RewardActions(
              isPortuguese:
                  RegExp(r'^(pt|br)([_-]|$)').hasMatch(Intl.getCurrentLocale()),
            ),
          ],
        ),
      ),
    );
  }

  void _showErrorDialog(String message) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Text(S.of(context).error),
          content: SingleChildScrollView(
            child: ListBody(
              children: <Widget>[Text(message)],
            ),
          ),
          actions: <Widget>[
            TextButton(
              child: Text(S.of(context).close),
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        );
      },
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
