# Notification Permission System Documentation

## Overview

This document explains the notification permission system implemented in the Buddy app. The system ensures that:

1. **First Launch**: Users are prompted to enable notifications when they open the app for the first time after installation
2. **Default Behavior**: Notifications are enabled by default to maximize engagement
3. **Persistent Reminders**: If a user disables notifications, the app will remind them to re-enable periodically
4. **Settings Integration**: Users can manage notification preferences from the app settings page

## Architecture

### Components

#### 1. **NotificationSettingsService** (`lib/services/notification_settings_service.dart`)
   - Manages notification permission state using `SharedPreferences`
   - Tracks first-launch status
   - Provides methods to check and request notification permissions
   - Syncs device notification status with app preferences
   - Handles permission request lifecycle

**Key Methods:**
- `init()` - Initialize the service
- `isFirstLaunch()` - Check if this is the first app launch
- `areNotificationsEnabled()` - Check if notifications are enabled in the app
- `requestNotificationPermission()` - Request permission from user
- `syncNotificationStatus()` - Sync device setting with app preference
- `enableNotifications()` / `disableNotifications()` - Update notification status

#### 2. **NotificationPermissionDialog** (`lib/widgets/notification_permission_dialog.dart`)
   - **NotificationPermissionDialog**: Shown on first launch to request permission
   - **NotificationDisabledReminderDialog**: Shown periodically if notifications are disabled

**Features:**
- Clean, user-friendly UI
- Explains why notifications are important
- Provides quick access to enable notifications
- Shows fallback options if user denies

#### 3. **NotificationPermissionHandler** (`lib/widgets/notification_permission_handler.dart`)
   - Wrapper widget that manages notification permission flow
   - Handles first-launch detection and permission requests
   - Periodically checks notification status (every 6 hours by default)
   - Reminds users if notifications are disabled

**Key Features:**
- Non-blocking app startup
- Periodic checks during app lifecycle
- Automatic sync when app comes to foreground
- Customizable check interval

#### 4. **Updated Settings Page** (`lib/screens/settings/settings_page.dart`)
   - Integrated with NotificationSettingsService
   - Users can toggle notifications on/off
   - Updates both Firestore and local preferences

## Flow Diagram

```
App Launch
    ↓
Initialize NotificationSettingsService
    ↓
Check if first launch? 
    ├─ YES → Show NotificationPermissionDialog
    │         ├─ User allows → Enable notifications
    │         └─ User denies → Disable notifications
    └─ NO → Check notification status periodically
              ├─ Disabled → Show NotificationDisabledReminderDialog
              └─ Enabled → Continue
    ↓
User can manage in Settings
```

## User Experience

### First Launch
1. User installs and opens the app
2. After UI is ready (~500ms), permission dialog appears
3. User can:
   - **Enable**: Notifications are enabled immediately
   - **Not Now**: Notifications are disabled, can be re-enabled later

### Subsequent Launches
1. App checks notification status every 6 hours
2. If notifications are disabled:
   - Show reminder dialog
   - User can enable from dialog
   - User can dismiss and enable later from Settings

### Settings Page
- Users can toggle notifications on/off anytime
- Changes are saved to both Firestore and local preferences
- Provides feedback on successful updates

## Technical Details

### SharedPreferences Keys
- `notifications_enabled` - Whether notifications are enabled
- `first_launch_completed` - Whether first launch setup is done
- `notification_permission_asked` - Whether we've asked for permission
- `last_notification_check` - Timestamp of last status check

### Permission Levels
The system checks three levels:
1. **Device Level**: Actual OS permission grant status
2. **App Level**: User's preference within the app
3. **Server Level**: Firestore user settings

### Auto-Sync Mechanism
- When app comes to foreground, notification status is synced
- If disabled on device but enabled in app, app preference is updated
- If enabled on device but disabled in app, app preference is updated

## Configuration

### Customizable in NotificationPermissionHandler

```dart
NotificationPermissionHandler(
  child: AuthStateHandler(),
  showOnFirstLaunch: true,  // Show dialog on first launch
  checkInterval: Duration(hours: 6),  // Check every 6 hours
)
```

## Integration Points

### Main App Setup
```dart
// In main.dart
home: NotificationPermissionHandler(
  child: AuthStateHandler(),
),
```

### Settings Integration
The settings page automatically uses NotificationSettingsService to:
- Load notification preference
- Update preference when user toggles
- Sync with device settings

### Firebase Integration
- FCM tokens are saved in Firestore
- User settings are stored in `user_settings` collection
- Notification status syncs between app and database

## Testing

### First Launch Behavior
1. Uninstall app completely
2. Reinstall and open
3. Permission dialog should appear

### Subsequent Launches
1. Open app normally
2. After 6+ hours, check notification status
3. If disabled, reminder should appear

### Settings Toggle
1. Go to Settings
2. Toggle Notifications
3. Verify status updates in Firestore

### Permission Denial
1. Allow first dialog to close
2. Disable notifications in device settings
3. Open app settings
4. Disable notifications toggle
5. Reminder should appear on next launch (or after 6+ hours)

## Error Handling

The system handles:
- Missing SharedPreferences data
- FCM/Permission request timeouts
- Web platform (skips mobile-specific features)
- Failed notification initialization
- User denying permissions at OS level

All errors are logged but don't block app startup.

## Future Enhancements

Possible improvements:
- Notification type preferences (messages, listings, updates)
- Smart reminder timing (don't show if user just denied)
- A/B testing on notification opt-in UX
- Analytics on permission grant rates
- Scheduled reminder notifications
- In-app banner instead of dialog option

## Migration Notes

For existing users:
- First launch check considers `first_launch_completed` flag
- Existing Firestore settings are preserved
- App syncs permissions on next launch
- No forced migration - happens organically

## Troubleshooting

**Problem**: Dialog not showing on first launch
- **Solution**: Check if `first_launch_completed` is already true in SharedPreferences

**Problem**: Permissions keep getting denied
- **Solution**: Check device notification settings, may have been disabled at OS level

**Problem**: Settings not syncing with Firestore
- **Solution**: Check Firebase connection and Firestore rules allow user updates

**Problem**: Reminders showing too frequently
- **Solution**: Increase `checkInterval` in NotificationPermissionHandler or check `last_notification_check` timestamp
