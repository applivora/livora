import 'package:flutter/material.dart';
import 'package:buddy/services/notification_settings_service.dart';
import 'package:buddy/widgets/notification_permission_dialog.dart';

/// Wrapper widget that handles notification permission requests
class NotificationPermissionHandler extends StatefulWidget {
  final Widget child;
  final bool showOnFirstLaunch;
  final Duration checkInterval;

  const NotificationPermissionHandler({
    super.key,
    required this.child,
    this.showOnFirstLaunch = true,
    this.checkInterval = const Duration(hours: 6),
  });

  @override
  State<NotificationPermissionHandler> createState() =>
      _NotificationPermissionHandlerState();
}

class _NotificationPermissionHandlerState
    extends State<NotificationPermissionHandler>
    with WidgetsBindingObserver {
  final _notificationService = NotificationSettingsService();
  late Future<void> _initializationFuture;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initializationFuture = _initializeNotifications();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _initializeNotifications() async {
    try {
      // Check if this is the first launch
      if (widget.showOnFirstLaunch &&
          _notificationService.isFirstLaunch() &&
          !_notificationService.hasAskedForNotificationPermission()) {
        // Show permission dialog after a small delay to ensure UI is ready
        await Future.delayed(const Duration(milliseconds: 500));

        if (mounted) {
          await _showNotificationPermissionDialog(isFirstLaunch: true);
        }

        // Mark first launch as completed
        await _notificationService.markFirstLaunchCompleted();
      } else {
        // Not first launch, but check if notifications are disabled
        // and remind user periodically
        await _checkNotificationStatusPeriodically();
      }
    } catch (e) {
      debugPrint('Error initializing notification permissions: $e');
    }
  }

  Future<void> _checkNotificationStatusPeriodically() async {
    try {
      final lastCheck = _notificationService.getLastNotificationCheckTime();
      final now = DateTime.now();

      // Check if we should show the reminder
      if (lastCheck == null ||
          now.difference(lastCheck).isNegative == false &&
              now.difference(lastCheck) > widget.checkInterval) {
        // Sync the status to ensure our preference matches device setting
        await _notificationService.syncNotificationStatus();

        // Update last check time
        await _notificationService.updateLastNotificationCheckTime();

        // If notifications are disabled, show reminder
        if (!_notificationService.areNotificationsEnabled()) {
          if (mounted) {
            await _showNotificationDisabledReminder();
          }
        }
      }
    } catch (e) {
      debugPrint('Error checking notification status: $e');
    }
  }

  Future<void> _showNotificationPermissionDialog({
    bool isFirstLaunch = false,
  }) async {
    if (!mounted) return;

    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder:
          (context) => NotificationPermissionDialog(
            isFirstLaunch: isFirstLaunch,
            onPermissionGranted: () {
              debugPrint('User granted notification permission');
            },
            onPermissionDenied: () {
              debugPrint('User denied notification permission');
            },
          ),
    );

    await _notificationService.markNotificationPermissionAsked();
  }

  Future<void> _showNotificationDisabledReminder() async {
    if (!mounted) return;

    await showDialog(
      context: context,
      barrierDismissible: true,
      builder:
          (context) => NotificationDisabledReminderDialog(
            onEnable: () {
              debugPrint('User enabled notifications from reminder');
            },
          ),
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      // App came to foreground, check notification status
      _checkNotificationStatusPeriodically();
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<void>(
      future: _initializationFuture,
      builder: (context, snapshot) {
        // Show the child regardless of initialization status
        // This prevents the app from being blocked
        return widget.child;
      },
    );
  }
}
