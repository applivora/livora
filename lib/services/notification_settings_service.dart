import 'package:shared_preferences/shared_preferences.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart' show kIsWeb, debugPrint;

/// Service to manage notification permission settings and first-launch detection
class NotificationSettingsService {
  static final NotificationSettingsService _instance =
      NotificationSettingsService._internal();

  factory NotificationSettingsService() {
    return _instance;
  }

  NotificationSettingsService._internal();

  // SharedPreferences keys
  static const String _notificationsEnabledKey = 'notifications_enabled';
  static const String _firstLaunchKey = 'first_launch_completed';
  static const String _notificationPermissionAskedKey =
      'notification_permission_asked';

  final _firebaseMessaging = FirebaseMessaging.instance;
  late SharedPreferences _prefs;

  /// Initialize the service
  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();

    // Set first launch flag if not already set
    if (!_prefs.containsKey(_firstLaunchKey)) {
      await _prefs.setBool(_firstLaunchKey, false);
      await _prefs.setBool(_notificationsEnabledKey, true); // Default enabled
    }
  }

  /// Check if this is the first launch of the app
  bool isFirstLaunch() {
    return !(_prefs.getBool(_firstLaunchKey) ?? false);
  }

  /// Mark first launch as completed
  Future<void> markFirstLaunchCompleted() async {
    await _prefs.setBool(_firstLaunchKey, true);
  }

  /// Check if notifications are enabled
  bool areNotificationsEnabled() {
    return _prefs.getBool(_notificationsEnabledKey) ??
        true; // Default to enabled
  }

  /// Set notification enabled status
  Future<void> setNotificationsEnabled(bool enabled) async {
    await _prefs.setBool(_notificationsEnabledKey, enabled);
  }

  /// Check if we've already asked for notification permission this session
  bool hasAskedForNotificationPermission() {
    return _prefs.getBool(_notificationPermissionAskedKey) ?? false;
  }

  /// Mark that we've asked for notification permission
  Future<void> markNotificationPermissionAsked() async {
    await _prefs.setBool(_notificationPermissionAskedKey, true);
  }

  /// Reset notification permission asked flag (useful for testing)
  Future<void> resetNotificationPermissionFlag() async {
    await _prefs.setBool(_notificationPermissionAskedKey, false);
  }

  /// Get current notification authorization status
  Future<AuthorizationStatus> getNotificationAuthorizationStatus() async {
    if (kIsWeb) {
      return AuthorizationStatus.notDetermined;
    }

    final settings = await _firebaseMessaging.getNotificationSettings();
    return settings.authorizationStatus;
  }

  /// Request notification permission with improved UX
  /// Returns true if permission was granted, false otherwise
  Future<bool> requestNotificationPermission() async {
    if (kIsWeb) {
      return false;
    }

    try {
      // Check current status first
      final currentStatus = await getNotificationAuthorizationStatus();

      // If already authorized, return true
      if (currentStatus == AuthorizationStatus.authorized) {
        await setNotificationsEnabled(true);
        return true;
      }

      // If denied, return false without asking again
      if (currentStatus == AuthorizationStatus.denied) {
        await setNotificationsEnabled(false);
        return false;
      }

      // Request permission
      final settings = await _firebaseMessaging
          .requestPermission(
            alert: true,
            badge: true,
            sound: true,
            provisional: false,
          )
          .timeout(const Duration(seconds: 5));

      final isGranted =
          settings.authorizationStatus == AuthorizationStatus.authorized;

      if (isGranted) {
        await setNotificationsEnabled(true);
      } else {
        await setNotificationsEnabled(false);
      }

      return isGranted;
    } catch (e) {
      debugPrint('Error requesting notification permission: $e');
      return false;
    }
  }

  /// Check if notification permission is currently enabled on device
  /// This checks the actual device settings, not our preference
  Future<bool> isNotificationPermissionGrantedOnDevice() async {
    if (kIsWeb) {
      return false;
    }

    try {
      final status = await getNotificationAuthorizationStatus();
      return status == AuthorizationStatus.authorized;
    } catch (e) {
      debugPrint('Error checking notification permission: $e');
      return false;
    }
  }

  /// Enable notifications (opens app settings if needed)
  Future<void> enableNotifications() async {
    if (kIsWeb) {
      return;
    }

    try {
      await setNotificationsEnabled(true);

      // Check if actually enabled
      final isEnabled = await isNotificationPermissionGrantedOnDevice();
      if (!isEnabled) {
        // If not enabled, request permission
        await requestNotificationPermission();
      }
    } catch (e) {
      debugPrint('Error enabling notifications: $e');
    }
  }

  /// Disable notifications
  Future<void> disableNotifications() async {
    await setNotificationsEnabled(false);
  }

  /// Get last notification check time
  DateTime? getLastNotificationCheckTime() {
    final timestamp = _prefs.getInt('last_notification_check');
    if (timestamp != null) {
      return DateTime.fromMillisecondsSinceEpoch(timestamp);
    }
    return null;
  }

  /// Update last notification check time
  Future<void> updateLastNotificationCheckTime() async {
    await _prefs.setInt(
      'last_notification_check',
      DateTime.now().millisecondsSinceEpoch,
    );
  }

  /// Sync device notification status with our preference
  /// Call this periodically to keep settings in sync
  Future<void> syncNotificationStatus() async {
    if (kIsWeb) {
      return;
    }

    try {
      final isGrantedOnDevice = await isNotificationPermissionGrantedOnDevice();
      final isEnabledInApp = areNotificationsEnabled();

      // If disabled on device but enabled in app, update app preference
      if (!isGrantedOnDevice && isEnabledInApp) {
        await setNotificationsEnabled(false);
      }
      // If enabled on device but disabled in app, enable in app
      else if (isGrantedOnDevice && !isEnabledInApp) {
        await setNotificationsEnabled(true);
      }
    } catch (e) {
      debugPrint('Error syncing notification status: $e');
    }
  }
}
