import 'package:firebase_auth/firebase_auth.dart';

/// Anonymous Firebase Auth identity. This is the caller identity Cloud
/// Functions use to look up credit balance / entitlement — it is NOT a
/// user account (no email/password, nothing to log into). Re-installing
/// the app creates a new anonymous identity; subscription entitlements
/// survive that via "restore purchases" re-linking by store transaction id
/// (see functions/src/lib/credits.ts and the plan doc for why).
class AuthRepository {
  Future<String> ensureSignedIn() async {
    final auth = FirebaseAuth.instance;
    final current = auth.currentUser;
    if (current != null) return current.uid;
    final credential = await auth.signInAnonymously();
    return credential.user!.uid;
  }

  String? get currentUid => FirebaseAuth.instance.currentUser?.uid;
}
