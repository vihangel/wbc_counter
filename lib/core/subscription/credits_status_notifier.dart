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
    try {
      final uid = await _auth.ensureSignedIn();
      if (_disposed) return;
      try {
        await Supabase.instance.client.functions.invoke('ensure-user');
      } catch (error) {
        debugPrint('Credit initialization unavailable');
      }
      if (_disposed) return;
      _subscription = _repository.watch(uid).listen((value) {
        status = value;
        isReady = true;
        notifyListeners();
      }, onError: (Object error) {
        isReady = false;
        notifyListeners();
      });
    } catch (error) {
      debugPrint('Credit session unavailable');
    }
  }

  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    _subscription?.cancel();
    super.dispose();
  }
}
