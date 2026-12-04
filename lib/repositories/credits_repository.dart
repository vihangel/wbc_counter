import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:wbc_counter/models/credits_status_model.dart';

/// Reads the live credit/subscription status for the current user via
/// Supabase Realtime.
///
/// The balance the client sees here is read-only — every write happens
/// server-side (Edge Functions / the `wbc_spend_credit` Postgres
/// function), see supabase/functions/_shared/credits.ts and
/// supabase/migrations/. This class only combines the two tables
/// (`wbc_user_credits` for the free-trial balance and `wbc_entitlements`
/// for an active subscription's balance, gated by RLS to the caller's own
/// rows) into a single stream for the UI.
class CreditsRepository {
  final _client = Supabase.instance.client;

  Stream<CreditsStatus> watch(String uid) {
    final controller = StreamController<CreditsStatus>.broadcast();
    StreamSubscription<List<Map<String, dynamic>>>? entitlementSub;

    final userSub = _client
        .from('wbc_user_credits')
        .stream(primaryKey: ['user_id'])
        .eq('user_id', uid)
        .listen((rows) {
          entitlementSub?.cancel();
          final user = rows.isNotEmpty ? rows.first : <String, dynamic>{};
          final entitlementId = user['entitlement_id'] as String?;
          final freeCredits =
              ((user['free_credits_remaining'] as num?)?.toInt() ?? 0) +
                  ((user['bonus_credits_remaining'] as num?)?.toInt() ?? 0);

          if (entitlementId == null) {
            controller.add(CreditsStatus(
              isSubscriber: false,
              creditsRemaining: freeCredits,
            ));
            return;
          }

          entitlementSub = _client
              .from('wbc_entitlements')
              .stream(primaryKey: ['id'])
              .eq('id', entitlementId)
              .listen((entRows) {
                final ent = entRows.isNotEmpty ? entRows.first : null;
                final entCredits =
                    (ent?['credits_remaining'] as num?)?.toInt() ?? 0;
                final expiresAt =
                    DateTime.tryParse(ent?['expires_at'] as String? ?? '');
                final isActive = ent?['status'] == 'active' &&
                    (expiresAt?.isAfter(DateTime.now()) ?? false);

                controller.add(CreditsStatus(
                  isSubscriber: isActive,
                  creditsRemaining: (isActive ? entCredits : 0) + freeCredits,
                  planProductId:
                      isActive ? (ent?['product_id'] as String?) : null,
                  expiresAt: expiresAt,
                ));
              }, onError: controller.addError);
        }, onError: controller.addError);

    controller.onCancel = () {
      userSub.cancel();
      entitlementSub?.cancel();
    };

    return controller.stream;
  }
}
