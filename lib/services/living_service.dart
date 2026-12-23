import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:buddy/models/living.dart';
import 'package:buddy/services/analytics_service.dart';

/// Private per-user data and partner tiles for the Living tab.
class LivingService {
  static DocumentReference<Map<String, dynamic>>? _private(String doc) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    return uid == null
        ? null
        : FirebaseFirestore.instance
            .collection('users')
            .doc(uid)
            .collection('private')
            .doc(doc);
  }

  static Stream<Map<String, dynamic>?> _watch(String doc) =>
      _private(doc)?.snapshots().map((s) => s.data()) ?? Stream.value(null);

  static Stream<ChecklistState> checklist() =>
      _watch('checklist').map(ChecklistState.fromMap);

  static Future<void> tick(String id, bool done) async => _private(
    'checklist',
  )?.set({
    'done': done ? FieldValue.arrayUnion([id]) : FieldValue.arrayRemove([id]),
  }, SetOptions(merge: true));

  static Future<void> dismissChecklist() async =>
      _private('checklist')?.set({'dismissed': true}, SetOptions(merge: true));

  /// Active partners for this person, or none if they cannot be loaded.
  static Future<List<LivingPartner>> partners({
    required String? cityId,
    required String? persona,
  }) async {
    if (cityId == null) return const [];
    try {
      final result =
          await FirebaseFirestore.instance
              .collection('living_partners')
              .where('isActive', isEqualTo: true)
              .get();
      return [
        for (final doc in result.docs)
          if (LivingPartner.fromMap(doc.id, doc.data()) case final p?)
            if (p.visibleTo(cityId: cityId, persona: persona)) p,
      ]..sort((a, b) => b.priority.compareTo(a.priority));
    } catch (e) {
      debugPrint('Could not load partners: $e');
      return const [];
    }
  }

  /// Opens the partner's app when it handles the link, else the website.
  static Future<bool> openPartner(LivingPartner partner, String? cityId) async {
    AnalyticsService.log('partner_opened', {
      'partner': partner.id,
      'city': cityId,
    });
    final link = partner.link(ios: defaultTargetPlatform == TargetPlatform.iOS);
    try {
      if (!kIsWeb &&
          await launchUrl(
            link,
            mode: LaunchMode.externalNonBrowserApplication,
          )) {
        return true;
      }
    } catch (_) {
      // No app for this link
    }
    try {
      return await launchUrl(
        partner.link(),
        mode: LaunchMode.externalApplication,
      );
    } catch (e) {
      debugPrint('Could not open partner: $e');
      return false;
    }
  }
}
