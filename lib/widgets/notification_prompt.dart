import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:buddy/services/notification_settings_service.dart';
import 'package:buddy/widgets/notification_permission_dialog.dart';

/// Asks for notification permission once, at a moment when it is useful:
/// after a first message or a saved search.
Future<void> maybeAskForNotifications(BuildContext context) async {
  if (kIsWeb) return;
  try {
    final service = NotificationSettingsService();
    await service.init();
    if (service.hasAskedForNotificationPermission() || !context.mounted) return;
    await service.markNotificationPermissionAsked();
    if (!context.mounted) return;
    await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder:
          (_) => NotificationPermissionDialog(
            isFirstLaunch: true,
            onPermissionGranted: () {},
            onPermissionDenied: () {},
          ),
    );
  } catch (e) {
    debugPrint('Could not ask for notifications: $e');
  }
}
