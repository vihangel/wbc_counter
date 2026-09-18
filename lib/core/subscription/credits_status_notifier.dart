import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:wbc_counter/models/credits_status_model.dart';
import 'package:wbc_counter/repositories/auth_repository.dart';
import 'package:wbc_counter/repositories/credits_repository.dart';

/// App-wide live view of the signed-in user's credit balance / subscriber
/// status. Wraps `CreditsRepository.watch` in a `ChangeNotifier` so any
/// widget can `context.watch<CreditsStatusNotifier>()` to gate the AI
/// features or hide ads for subscribers.
class CreditsStatusNotifier extends ChangeNotifier {
  final _auth = AuthRepository();
  final _repository = CreditsRepository();
  StreamSubscription<CreditsStatus>? _subscription;

  CreditsStatus status = CreditsStatus.empty;
  bool isReady = false;

  Future<void> start() async {
    final uid = await _auth.ensureSignedIn();
    try {
      await Supabase.instance.client.functions.invoke('ensure-user');
    } catch (_) {
      // Non-fatal: the same bootstrap also happens lazily inside
      // analyze-cell-image / analyze-report on first use.
    }
    _subscription = _repository.watch(uid).listen((value) {
      status = value;
      isReady = true;
      notifyListeners();
    });
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}
