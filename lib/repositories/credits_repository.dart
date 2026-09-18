import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:wbc_counter/models/credits_status_model.dart';

/// Reads the live credit/subscription status for the current user.
///
/// The balance the client sees here is read-only — every write happens
/// server-side (Cloud Functions), see functions/src/lib/credits.ts. This
/// class only combines the two documents (`users/{uid}` for the free-trial
/// balance and `entitlements/{id}` for an active subscription's balance,
/// see firestore.rules) into a single stream for the UI.
class CreditsRepository {
  final _firestore = FirebaseFirestore.instance;

  Stream<CreditsStatus> watch(String uid) {
    final controller = StreamController<CreditsStatus>.broadcast();
    StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? entitlementSub;

    final userSub = _firestore
        .collection('users')
        .doc(uid)
        .snapshots()
        .listen((userSnap) {
      entitlementSub?.cancel();
      final user = userSnap.data() ?? {};
      final entitlementId = user['entitlementId'] as String?;
      final freeCredits = (user['freeCreditsRemaining'] as num?)?.toInt() ?? 0;

      if (entitlementId == null) {
        controller.add(CreditsStatus(
          isSubscriber: false,
          creditsRemaining: freeCredits,
        ));
        return;
      }

      entitlementSub = _firestore
          .collection('entitlements')
          .doc(entitlementId)
          .snapshots()
          .listen((entSnap) {
        final ent = entSnap.data();
        final isActive = ent?['status'] == 'active';
        final entCredits = (ent?['creditsRemaining'] as num?)?.toInt() ?? 0;
        final expiresAtTs = ent?['expiresAt'] as Timestamp?;

        controller.add(CreditsStatus(
          isSubscriber: isActive,
          creditsRemaining: isActive ? entCredits : freeCredits,
          planProductId: isActive ? (ent?['productId'] as String?) : null,
          expiresAt: expiresAtTs?.toDate(),
        ));
      });
    });

    controller.onCancel = () {
      userSub.cancel();
      entitlementSub?.cancel();
    };

    return controller.stream;
  }
}
