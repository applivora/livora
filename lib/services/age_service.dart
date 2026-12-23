import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:buddy/config/age.dart';
import 'package:buddy/services/analytics_service.dart';

/// The user's self-declared age, kept private, and the limits that follow.
class AgeService {
  static DocumentReference<Map<String, dynamic>>? _ref() {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return null;
    return FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .collection('private')
        .doc('age');
  }

  static Future<int?> age() async => (await _ref()?.get())?.data()?['age'];

  static Future<void> setAge(int age) async {
    await _ref()?.set({'age': age, 'updatedAt': FieldValue.serverTimestamp()});
    await _apply(age);
  }

  /// Call after sign-in, so another account's limits do not carry over.
  static Future<void> applyForCurrentUser() async {
    try {
      await _apply(await age());
    } catch (e) {
      debugPrint('Could not apply age settings: $e');
    }
  }

  static Future<void> _apply(int? age) async {
    final minor = age != null && isMinorAge(age);
    await AnalyticsService.setEnabled(!minor);
    if (kIsWeb) return;
    await MobileAds.instance.updateRequestConfiguration(
      RequestConfiguration(
        tagForUnderAgeOfConsent:
            minor
                ? TagForUnderAgeOfConsent.yes
                : TagForUnderAgeOfConsent.unspecified,
      ),
    );
  }
}
