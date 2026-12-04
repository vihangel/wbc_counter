import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:wbc_counter/repositories/auth_repository.dart';

enum RewardResult { credited, pending, limit, unavailable, dismissed }

class RewardRepository {
  static Future<void>? _consentUpdate;
  static Future<InitializationStatus>? _adsInitialization;

  Future<void> updateConsent() {
    return _consentUpdate ??= _requestConsent().timeout(
      const Duration(seconds: 30),
      onTimeout: () {
        _consentUpdate = null;
      },
    );
  }

  Future<void> _requestConsent() async {
    final complete = Completer<void>();
    ConsentInformation.instance.requestConsentInfoUpdate(
      ConsentRequestParameters(),
      () => ConsentForm.loadAndShowConsentFormIfRequired(
        (_) => complete.complete(),
      ),
      (_) => complete.complete(),
    );
    await complete.future;
  }

  Future<bool> canRequestAds() async {
    if (!Platform.isAndroid && !Platform.isIOS) return false;
    try {
      await updateConsent();
      if (!await ConsentInformation.instance.canRequestAds()) return false;
      await (_adsInitialization ??= MobileAds.instance.initialize());
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<RewardResult> show() async {
    if (!await canRequestAds()) {
      return RewardResult.unavailable;
    }
    await AuthRepository().ensureSignedIn();
    final functions = Supabase.instance.client.functions;
    try {
      final response = await functions.invoke('wbc-reward', body: {
        'platform': Platform.isAndroid ? 'android' : 'ios',
      });
      final data = response.data as Map<String, dynamic>;
      final attempt = data['attempt'] as String;
      final unit = kReleaseMode
          ? data['adUnitId'] as String
          : Platform.isAndroid
              ? 'ca-app-pub-3940256099942544/5224354917'
              : 'ca-app-pub-3940256099942544/1712485313';
      if (!await _showAd(unit, attempt)) {
        return RewardResult.dismissed;
      }
      for (var check = 0; check < 5; check++) {
        final status = await functions.invoke('wbc-reward', body: {
          'attempt': attempt,
        });
        final state = (status.data as Map)['state'];
        if (state == 'credited') return RewardResult.credited;
        if (state == 'limit') return RewardResult.limit;
        if (check < 4) await Future<void>.delayed(const Duration(seconds: 2));
      }
      return RewardResult.pending;
    } on FunctionException catch (error) {
      return error.status == 429
          ? RewardResult.limit
          : RewardResult.unavailable;
    }
  }

  Future<bool> _showAd(String adUnitId, String attempt) async {
    final loaded = Completer<RewardedAd?>();
    await RewardedAd.load(
      adUnitId: adUnitId,
      request: const AdRequest(),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: loaded.complete,
        onAdFailedToLoad: (_) => loaded.complete(null),
      ),
    );
    final ad = await loaded.future;
    if (ad == null) throw StateError("Rewarded ad unavailable");
    final closed = Completer<bool>();
    var earned = false;
    try {
      await ad.setServerSideOptions(
        ServerSideVerificationOptions(customData: attempt),
      );
      ad.fullScreenContentCallback = FullScreenContentCallback(
        onAdDismissedFullScreenContent: (_) => closed.complete(earned),
        onAdFailedToShowFullScreenContent: (_, error) => closed.complete(false),
      );
      await ad.show(onUserEarnedReward: (_, reward) => earned = true);
      return await closed.future;
    } finally {
      await ad.dispose();
    }
  }
}
