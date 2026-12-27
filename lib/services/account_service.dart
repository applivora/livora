import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:buddy/models/onboarding_draft.dart';
import 'package:buddy/services/analytics_service.dart';
import 'package:buddy/services/contact_service.dart';
import 'package:buddy/services/onboarding_store.dart';
import 'package:buddy/services/user_repository.dart';

/// Sign-in and the single place where user documents are created.
class AccountService {
  static DocumentReference<Map<String, dynamic>> _userRef(String uid) =>
      FirebaseFirestore.instance.collection('users').doc(uid);

  /// Returns false if the user cancelled.
  static Future<bool> signInWithGoogle() async {
    if (kIsWeb) {
      final result = await FirebaseAuth.instance.signInWithPopup(
        GoogleAuthProvider(),
      );
      return result.user != null;
    }
    await GoogleSignIn().signOut(); // Always offer the account picker
    final account = await GoogleSignIn().signIn();
    if (account == null) return false;
    final auth = await account.authentication;
    final result = await FirebaseAuth.instance.signInWithCredential(
      GoogleAuthProvider.credential(
        accessToken: auth.accessToken,
        idToken: auth.idToken,
      ),
    );
    return result.user != null;
  }

  static Future<({bool hasProfile, bool suspended})> state(String uid) async {
    final doc = await _userRef(uid).get().timeout(const Duration(seconds: 10));
    final data = doc.data();
    return (
      hasProfile: (data?['username'] ?? '').toString().trim().isNotEmpty,
      suspended: data?['accountStatus'] == 'suspended',
    );
  }

  /// Creates or completes the user document, including onboarding answers.
  static Future<void> createUserDoc(String name) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw StateError('Not signed in');
    final ref = _userRef(user.uid);
    final existing = await ref.get();
    final draft = await OnboardingStore.loadDraft();
    final prefs = draft?.toPrefs() ?? const {};
    await ref.set({
      'userId': user.uid,
      'username': name,
      if (user.phoneNumber != null) 'phoneVerified': true,
      if (!existing.exists) 'profileImageUrl': user.photoURL ?? '',
      if (!existing.exists) 'accountStatus': 'active',
      if (!existing.exists) 'createdAt': DateTime.now().toIso8601String(),
      if (prefs.isNotEmpty)
        'prefs': {...prefs, 'updatedAt': FieldValue.serverTimestamp()},
    }, SetOptions(merge: true));
    await ContactService.save(email: user.email, phone: user.phoneNumber);
    await user.updateDisplayName(name);
    final method =
        user.providerData.any((p) => p.providerId == 'google.com')
            ? 'google'
            : 'phone';
    await AnalyticsService.log('signup_complete', {
      'method': method,
      'goal': draft?.goal,
    });
  }

  /// Saves answers changed after sign-up.
  static Future<void> savePrefs(OnboardingDraft draft) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw StateError('Not signed in');
    await _userRef(user.uid).set({
      'prefs': {...draft.toPrefs(), 'updatedAt': FieldValue.serverTimestamp()},
    }, SetOptions(mergeFields: ['prefs'])); // Replaces, so cleared answers go
    UserRepository().invalidateUser(user.uid);
  }

  /// Deletes the account and its data on the server, then signs out.
  static Future<void> deleteAccount() async {
    await FirebaseFunctions.instance
        .httpsCallable(
          'deleteAccount',
          options: HttpsCallableOptions(timeout: const Duration(minutes: 5)),
        )
        .call<void>({'confirm': 'DELETE'});
    // The account is gone, so nothing below may look like a failed deletion
    try {
      await (await SharedPreferences.getInstance()).clear();
      if (!kIsWeb) await GoogleSignIn().signOut();
    } catch (e) {
      debugPrint('Could not clear this phone: $e');
    }
    await FirebaseAuth.instance.signOut();
  }

  /// For users who already have a profile: save any pending answers.
  static Future<void> applyDraft() async {
    final user = FirebaseAuth.instance.currentUser;
    final draft = await OnboardingStore.loadDraft();
    if (user == null || draft == null) return;
    final prefs = draft.toPrefs();
    if (prefs.isNotEmpty) {
      await _userRef(user.uid).set({
        'prefs': {...prefs, 'updatedAt': FieldValue.serverTimestamp()},
      }, SetOptions(merge: true));
    }
    await OnboardingStore.clearDraft();
  }
}
