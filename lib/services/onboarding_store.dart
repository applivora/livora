import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:buddy/models/onboarding_draft.dart';

/// Local onboarding state.
class OnboardingStore {
  static const _draftKey = 'onboarding_draft_v1';
  static const _seenKey = 'onboarding_seen_v1';

  static Future<OnboardingDraft?> loadDraft() async {
    final raw = (await SharedPreferences.getInstance()).getString(_draftKey);
    if (raw == null) return null;
    try {
      return OnboardingDraft.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  static Future<void> saveDraft(OnboardingDraft draft) async =>
      (await SharedPreferences.getInstance()).setString(
        _draftKey,
        jsonEncode(draft.toJson()),
      );

  static Future<void> clearDraft() async =>
      (await SharedPreferences.getInstance()).remove(_draftKey);

  static Future<bool> seen() async =>
      (await SharedPreferences.getInstance()).getBool(_seenKey) ?? false;

  static Future<void> markSeen() async =>
      (await SharedPreferences.getInstance()).setBool(_seenKey, true);
}
