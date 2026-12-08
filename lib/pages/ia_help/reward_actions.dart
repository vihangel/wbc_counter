import 'package:wbc_counter/generated/l10n.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:provider/provider.dart';
import 'package:wbc_counter/core/subscription/credits_status_notifier.dart';
import 'package:wbc_counter/repositories/auth_repository.dart';
import 'package:wbc_counter/repositories/reward_repository.dart';

class RewardActions extends StatefulWidget {
  const RewardActions({super.key});

  @override
  State<RewardActions> createState() => _RewardActionsState();
}

class _RewardActionsState extends State<RewardActions> {
  final _repository = RewardRepository();
  bool _busy = false;
  bool _privacyOptions = false;

  void _message(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _watch() async {
    setState(() => _busy = true);
    try {
      final result = await _repository.show();
      if (!mounted) return;
      final s = S.of(context);
      final message = switch (result) {
        RewardResult.credited => s.creditAdded,
        RewardResult.pending => s.creditPending,
        RewardResult.limit => s.rewardLimit,
        RewardResult.unavailable => s.rewardUnavailable,
        RewardResult.dismissed => null,
      };
      if (message != null) _message(message);
    } catch (_) {
      if (mounted) _message(S.of(context).rewardUnavailable);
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
      if (mounted) _message(S.of(context).supportIdCopied);
    } catch (_) {
      if (mounted) _message(S.of(context).supportIdCopyFailed);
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
            S.of(context).availableCredits(credits.status.creditsRemaining),
            textAlign: TextAlign.center,
          ),
        if (mobile) ...[
          OutlinedButton.icon(
            onPressed: _busy ? null : _watch,
            icon: const Icon(Icons.ondemand_video_outlined),
            label: Text(S.of(context).watchForCredit),
          ),
          Text(
            S.of(context).rewardDailyLimit,
            textAlign: TextAlign.center,
          ),
        ],
        if (_privacyOptions)
          TextButton(
            onPressed: () => ConsentForm.showPrivacyOptionsForm((_) {}),
            child: Text(S.of(context).adPrivacy),
          ),
        TextButton(
          onPressed: _busy ? null : _copySupportId,
          child: Text(S.of(context).copySupportId),
        ),
      ],
    );
  }
}
