import 'package:flutter/material.dart';
import 'package:buddy/services/notification_settings_service.dart';

class NotificationPermissionDialog extends StatefulWidget {
  final VoidCallback? onPermissionGranted;
  final VoidCallback? onPermissionDenied;
  final bool isFirstLaunch;

  const NotificationPermissionDialog({
    super.key,
    this.onPermissionGranted,
    this.onPermissionDenied,
    this.isFirstLaunch = true,
  });

  @override
  State<NotificationPermissionDialog> createState() =>
      _NotificationPermissionDialogState();
}

class _NotificationPermissionDialogState
    extends State<NotificationPermissionDialog> {
  final _notificationService = NotificationSettingsService();
  bool _isLoading = false;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Enable Notifications?'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 8),
          const Text(
            'Stay updated with messages, listings, and important app notifications.',
            style: TextStyle(fontSize: 14),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.blue.withAlpha(26),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Row(
              children: [
                Icon(Icons.notifications_active, color: Colors.blue, size: 20),
                SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'We\'ll notify you about messages and updates',
                    style: TextStyle(fontSize: 13),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: _isLoading ? null : _handleDenyPermission,
          child: const Text('Not Now'),
        ),
        ElevatedButton(
          onPressed: _isLoading ? null : _handleAllowPermission,
          child:
              _isLoading
                  ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                  : const Text('Enable'),
        ),
      ],
    );
  }

  Future<void> _handleAllowPermission() async {
    setState(() => _isLoading = true);

    try {
      final granted =
          await _notificationService.requestNotificationPermission();

      if (!mounted) return;

      setState(() => _isLoading = false);

      if (granted) {
        widget.onPermissionGranted?.call();
        Navigator.of(context).pop(true);

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Notifications enabled successfully'),
            duration: Duration(seconds: 2),
          ),
        );
      } else {
        _showPermissionDeniedDialog();
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      debugPrint('Permission error: $e');
      _showPermissionDeniedDialog();
    }
  }

  Future<void> _handleDenyPermission() async {
    await _notificationService.setNotificationsEnabled(false);
    widget.onPermissionDenied?.call();
    if (!mounted) return;
    Navigator.of(context).pop(false);
  }

  void _showPermissionDeniedDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder:
          (ctx) => AlertDialog(
            title: const Text('Notifications Disabled'),
            content: const Text(
              'Notifications are disabled. You can enable them anytime in Settings.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('OK'),
              ),
              ElevatedButton(
                onPressed: () {
                  _notificationService.enableNotifications();
                  Navigator.of(ctx).pop(); // close this dialog
                  Navigator.of(context).pop(false); // close permission dialog
                },
                child: const Text('Open Settings'),
              ),
            ],
          ),
    );
  }
}

/// Reminder dialog when notifications are disabled
class NotificationDisabledReminderDialog extends StatefulWidget {
  final VoidCallback? onEnable;

  const NotificationDisabledReminderDialog({super.key, this.onEnable});

  @override
  State<NotificationDisabledReminderDialog> createState() =>
      _NotificationDisabledReminderDialogState();
}

class _NotificationDisabledReminderDialogState
    extends State<NotificationDisabledReminderDialog> {
  final _notificationService = NotificationSettingsService();
  bool _isLoading = false;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Enable Notifications'),
      content: const Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(height: 8),
          Text(
            'You have notifications turned off. Enable them to receive important updates.',
            style: TextStyle(fontSize: 14),
          ),
          SizedBox(height: 16),
          Icon(Icons.notifications_off, color: Colors.orange, size: 32),
        ],
      ),
      actions: [
        TextButton(
          onPressed: _isLoading ? null : () => Navigator.pop(context),
          child: const Text('Dismiss'),
        ),
        ElevatedButton(
          onPressed: _isLoading ? null : _handleEnableNotifications,
          child:
              _isLoading
                  ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                  : const Text('Enable Now'),
        ),
      ],
    );
  }

  Future<void> _handleEnableNotifications() async {
    setState(() => _isLoading = true);

    try {
      await _notificationService.enableNotifications();

      if (!mounted) return;

      setState(() => _isLoading = false);
      widget.onEnable?.call();
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      debugPrint('Enable error: $e');
    }
  }
}
