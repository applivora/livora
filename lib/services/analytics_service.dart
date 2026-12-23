import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Product events. Never pass names, phone numbers, exact locations or
/// individual vibe answers.
class AnalyticsService {
  static const _offKey = 'analytics_off';

  static Future<void> log(String name, [Map<String, Object?>? params]) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool(_offKey) ?? false) return;
      await FirebaseAnalytics.instance.logEvent(
        name: name,
        parameters: {
          for (final e in (params ?? const {}).entries)
            if (e.value != null) e.key: e.value!,
        },
      );
    } catch (e) {
      debugPrint('Analytics event $name failed: $e');
    }
  }

  /// Turns collection off (users under 18) or back on.
  static Future<void> setEnabled(bool enabled) async {
    try {
      (await SharedPreferences.getInstance()).setBool(_offKey, !enabled);
      await FirebaseAnalytics.instance.setAnalyticsCollectionEnabled(enabled);
    } catch (e) {
      debugPrint('Could not change analytics setting: $e');
    }
  }
}
