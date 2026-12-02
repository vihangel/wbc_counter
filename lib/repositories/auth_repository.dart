import 'package:supabase_flutter/supabase_flutter.dart';

/// Anonymous Supabase Auth identity. This is the caller identity Edge
/// Functions use to look up credit balance / entitlement — it is NOT a
/// user account (no email/password, nothing to log into). Re-installing
/// the app creates a new anonymous identity; subscription entitlements
/// survive that via "restore purchases" re-linking by store transaction id
/// (see supabase/functions/_shared/entitlements.ts and the plan doc).
class AuthRepository {
  static Future<String>? _signIn;

  Future<String> ensureSignedIn() {
    return _signIn ??= _ensureSignedIn().whenComplete(() => _signIn = null);
  }

  Future<String> _ensureSignedIn() async {
    final auth = Supabase.instance.client.auth;
    final current = auth.currentUser;
    if (current != null) return current.id;
    final response = await auth.signInAnonymously();
    return response.user!.id;
  }

  String? get currentUid => Supabase.instance.client.auth.currentUser?.id;
}
