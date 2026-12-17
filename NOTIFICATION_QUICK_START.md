# Notification Permission System - Quick Start Guide

## Overview
The notification permission system automatically requests notification access from users on first app launch and reminds them if they disable notifications.

## How It Works

### On First App Launch
1. User opens the app for the first time
2. System detects this is first launch via `first_launch_completed` flag
3. After UI loads (~500ms), a friendly permission dialog appears
4. User can:
   - **Enable** → Notifications enabled immediately
   - **Not Now** → Notifications disabled, can re-enable later

### On Subsequent Launches
1. App checks notification status every 6 hours
2. If notifications are disabled:
   - Shows a reminder dialog
   - User can enable from dialog or from Settings

### In Settings
- Users can toggle notifications on/off anytime
- Changes sync with local preferences and Firestore
- Provides feedback on successful updates

## What Users See

### Permission Dialog (First Launch)
```
╔════════════════════════════════╗
║ Enable Notifications?          ║
│                                │
│ Stay updated with messages,    │
│ listings, and important app    │
│ notifications.                 │
│                                │
│ ┌──────────────────────────┐  │
│ │ 🔔 We'll notify you      │  │
│ │ about messages and      │  │
│ │ updates                 │  │
│ └──────────────────────────┘  │
│                                │
│ [Not Now]          [Enable]    │
╚════════════════════════════════╝
```

### Reminder Dialog (If Disabled)
```
╔════════════════════════════════╗
║ Enable Notifications           ║
│                                │
│ You have notifications turned  │
│ off. We recommend enabling     │
│ them to receive important      │
│ updates and messages.          │
│                                │
│ 🔔(off)                        │
│                                │
│ [Dismiss]        [Enable Now]  │
╚════════════════════════════════╝
```

### Settings Toggle
```
App Settings
┌────────────────────────────────┐
│ 🔔 Notification Settings  [ON] │
└────────────────────────────────┘
```

## Implementation Details

### Key Components

**NotificationSettingsService** (`lib/services/notification_settings_service.dart`)
- Manages permission state
- Tracks first launch
- Syncs with device settings

**NotificationPermissionHandler** (`lib/widgets/notification_permission_handler.dart`)
- Orchestrates the permission flow
- Handles timing and frequency
- Monitors app lifecycle

**Dialog Widgets** (`lib/widgets/notification_permission_dialog.dart`)
- Permission request UI
- Reminder UI
- User-friendly messaging

### How to Access Notification Status in Your Code

```dart
// Get the service
final notificationService = NotificationSettingsService();

// Check if notifications are enabled
bool isEnabled = notificationService.areNotificationsEnabled();

// Request permission programmatically
bool granted = await notificationService.requestNotificationPermission();

// Enable/disable notifications
await notificationService.enableNotifications();
await notificationService.disableNotifications();

// Check actual device permission
bool deviceGranted = await notificationService.isNotificationPermissionGrantedOnDevice();

// Sync device setting with app preference
await notificationService.syncNotificationStatus();
```

## Configuration

### Default Behavior
- Permission dialog shown on first launch: ✅ Yes
- Check interval for reminders: 6 hours
- Default notification state: Enabled

### To Customize

Edit `NotificationPermissionHandler` in `main.dart`:

```dart
home: NotificationPermissionHandler(
  child: AuthStateHandler(),
  showOnFirstLaunch: true,           // false to disable first launch dialog
  checkInterval: Duration(hours: 6), // Change reminder frequency
),
```

## Storage

### SharedPreferences Keys
User preferences are stored locally:
- `notifications_enabled` → Boolean toggle state
- `first_launch_completed` → First launch flag
- `notification_permission_asked` → Permission request tracking
- `last_notification_check` → Last status check timestamp

### Firestore Storage
User settings also stored in Firestore:
- Collection: `user_settings`
- Document ID: User's UID
- Field: `notifications_enabled`

This allows syncing across devices.

## Platform Support

| Platform | Support | Notes |
|----------|---------|-------|
| Android  | ✅ Full | Complete permission handling |
| iOS      | ✅ Full | iOS-specific permission flow |
| Web      | ✅ Partial | Features gracefully disabled |
| Windows  | ✅ Partial | Features gracefully disabled |
| macOS    | ✅ Partial | Features gracefully disabled |
| Linux    | ✅ Partial | Features gracefully disabled |

## Testing

### Test First Launch Behavior
1. Uninstall app completely
2. Reinstall from scratch
3. Permission dialog should appear

### Test Periodic Reminders
1. Wait 6+ hours (or modify `checkInterval` to `Duration(seconds: 10)` for testing)
2. App should show reminder if notifications disabled

### Test Settings Toggle
1. Go to Settings
2. Toggle Notifications on/off
3. Verify Firestore updates with new value

### Test Device Permission Sync
1. Disable notifications in device settings
2. Open app settings toggle
3. Should be disabled automatically

## Debugging

### Check SharedPreferences Values
```dart
final prefs = await SharedPreferences.getInstance();
print('Notifications enabled: ${prefs.getBool('notifications_enabled')}');
print('First launch: ${prefs.getBool('first_launch_completed')}');
print('Last check: ${prefs.getInt('last_notification_check')}');
```

### Enable Debug Logging
All permission operations log to console:
```
I: Starting background notification initialization...
I: Notification settings service initialized
I: User granted permission
I: FCM token saved successfully
```

### Reset for Testing
To reset and test first launch again:
```dart
final prefs = await SharedPreferences.getInstance();
await prefs.remove('first_launch_completed');
await prefs.remove('notification_permission_asked');
```

## Troubleshooting

### Dialog Never Appears
- Check `first_launch_completed` isn't already true
- Verify `showOnFirstLaunch: true` in NotificationPermissionHandler
- Check console for initialization errors

### Reminders Too Frequent
- Increase `checkInterval` duration
- Or manually update `last_notification_check` timestamp

### Permission Requests Keep Failing
- Check device has notification permission enabled
- Verify Firebase initialization succeeded
- Check Android/iOS app manifest permissions

### Settings Not Saving
- Verify Firestore is initialized
- Check user is authenticated
- Ensure Firestore rules allow user updates

## Best Practices

1. **Don't Force Permission** - Respect user choice, don't nag aggressively
2. **Explain Benefits** - Show why notifications are useful
3. **Provide Exit** - Always allow users to disable
4. **Sync Across Devices** - Both local and Firestore storage
5. **Handle Errors Gracefully** - App should work even if permission fails

## Future Features

Potential enhancements:
- [ ] Notification type preferences (messages vs updates)
- [ ] Smart timing (don't remind immediately after denial)
- [ ] In-app banner alternative to dialog
- [ ] Analytics tracking
- [ ] Scheduled reminders
- [ ] Permission breakdown by category

## Support

For issues or questions:
1. Check `NOTIFICATION_SYSTEM.md` for detailed documentation
2. Review console logs for initialization messages
3. Verify Firestore and Firebase setup
4. Check Android/iOS app manifest permissions
