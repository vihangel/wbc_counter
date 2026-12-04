import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:provider/provider.dart';
import 'package:wbc_counter/core/subscription/credits_status_notifier.dart';
import 'package:wbc_counter/repositories/auth_repository.dart';
import 'package:wbc_counter/repositories/reward_repository.dart';

class RewardActions extends StatefulWidget {
  const RewardActions({super.key, required this.isPortuguese});

  final bool isPortuguese;

  @override
  State<RewardActions> createState() => _RewardActionsState();
}

class _RewardActionsState extends State<RewardActions> {
  final _repository = RewardRepository();
  bool _busy = false;
  bool _privacyOptions = false;

  String _t(String pt, String en) => widget.isPortuguese ? pt : en;

  void _message(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _watch() async {
    setState(() => _busy = true);
    try {
      final result = await _repository.show();
      final message = switch (result) {
        RewardResult.credited => _t('1 crédito adicionado.', '1 credit added.'),
        RewardResult.pending => _t(
            'O crédito aparecerá após a confirmação do AdMob.',
            'Your credit will appear after AdMob confirms the reward.',
          ),
        RewardResult.limit => _t('Limite de vídeos atingido. Tente mais tarde.',
            'Video limit reached. Try again later.'),
        RewardResult.unavailable => _t('Vídeo indisponível no momento.',
            'No video is available right now.'),
        RewardResult.dismissed => null,
      };
      if (message != null) _message(message);
    } catch (_) {
      _message(_t('Vídeo indisponível no momento.',
          'No video is available right now.'));
    } finally {
      await _refreshPrivacyOptions();
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void initState() {
    super.initState();
    _refreshPrivacyOptions();
  }

  Future<void> _refreshPrivacyOptions() async {
    await _repository.canRequestAds();
    try {
      final status = await ConsentInformation.instance
          .getPrivacyOptionsRequirementStatus();
      if (mounted) {
        setState(() {
          _privacyOptions = status == PrivacyOptionsRequirementStatus.required;
        });
      }
    } catch (_) {
      // UMP may be unavailable on a simulator or outside mobile platforms.
    }
  }

  Future<void> _copySupportId() async {
    try {
      final id = await AuthRepository().ensureSignedIn();
      await Clipboard.setData(ClipboardData(text: id));
      _message(_t('ID de suporte copiado.', 'Support ID copied.'));
    } catch (_) {
      _message(_t(
          'Não foi possível copiar o ID.', 'Could not copy your support ID.'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final mobile = !kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS);
    final credits = context.watch<CreditsStatusNotifier>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (credits.isReady)
          Text(
            _t('Créditos disponíveis: ${credits.status.creditsRemaining}',
                'Available credits: ${credits.status.creditsRemaining}'),
            textAlign: TextAlign.center,
          ),
        if (mobile) ...[
          OutlinedButton.icon(
            onPressed: _busy ? null : _watch,
            icon: const Icon(Icons.ondemand_video_outlined),
            label: Text(_t('Assistir a um vídeo e ganhar 1 crédito',
                'Watch a video and earn 1 credit')),
          ),
          Text(
            _t('Até 2 créditos por dia (UTC).',
                'Up to 2 credits per day (UTC).'),
            textAlign: TextAlign.center,
          ),
        ],
        if (_privacyOptions)
          TextButton(
            onPressed: () => ConsentForm.showPrivacyOptionsForm((_) {}),
            child: Text(_t('Privacidade dos anúncios', 'Ad privacy')),
          ),
        TextButton(
          onPressed: _busy ? null : _copySupportId,
          child: Text(_t('Copiar ID para receber créditos de teste',
              'Copy support ID for test credits')),
        ),
      ],
    );
  }
}
