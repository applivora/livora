import 'package:firebase_auth/firebase_auth.dart';

/// Owner account that always has admin rights.
///
/// Keep in sync with `isAdminEmail()` in `firestore.rules`.
const String kAdminEmail = 'livora.app@gmail.com';

/// True when [user] is signed in with the owner admin email (verified).
bool isOwnerAdmin(User? user) {
  final email = user?.email?.toLowerCase();
  return email == kAdminEmail && (user?.emailVerified ?? false);
}
