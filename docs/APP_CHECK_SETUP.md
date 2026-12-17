# Firebase App Check Setup Guide

## Overview
Firebase App Check protects your backend resources from abuse by ensuring requests come from your authentic app, not bots or unauthorized clients.

## Prerequisites
- Firebase project with App Check enabled
- Android app: Google Play Integrity API or SafetyNet
- iOS app: DeviceCheck or App Attest
- Web app: reCAPTCHA v3 or Enterprise

---

## Step 1: Enable App Check in Firebase Console

1. Go to Firebase Console → Your Project
2. Navigate to **Build → App Check**
3. Click **Get Started**
4. Select your app (Android/iOS/Web)

---

## Step 2: Configure Per Platform

### Android Setup (Play Integrity API - Recommended)

1. In Firebase Console → App Check:
   - Select your Android app
   - Choose **Play Integrity**
   - Click **Save**

2. No code changes needed - Play Integrity is automatic

### iOS Setup (DeviceCheck)

1. In Firebase Console → App Check:
   - Select your iOS app
   - Choose **DeviceCheck**
   - Click **Save**

2. No code changes needed - DeviceCheck is automatic

### Web Setup (reCAPTCHA v3)

1. Go to [Google reCAPTCHA](https://www.google.com/recaptcha/admin)
2. Register a new site:
   - Type: reCAPTCHA v3
   - Domains: Add your domain(s)
3. Copy **site key** and **secret key**

4. In Firebase Console → App Check:
   - Select your web app
   - Choose **reCAPTCHA v3**
   - Paste **site key**
   - Click **Save**

---

## Step 3: Add App Check to Flutter App

### Update `main.dart`

Add initialization code:

```dart
import 'package:firebase_app_check/firebase_app_check.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // Initialize App Check
  await FirebaseAppCheck.instance.activate(
    // Android: Play Integrity (automatic)
    androidProvider: AndroidProvider.playIntegrity,
    // iOS: DeviceCheck (automatic)
    appleProvider: AppleProvider.deviceCheck,
    // Web: reCAPTCHA v3
    webRecaptchaSiteKey: 'YOUR_RECAPTCHA_SITE_KEY', // Replace with your key
  );

  runApp(const MyApp());
}
```

---

## Step 4: Enforce App Check on Cloud Functions

Update Cloud Functions to require App Check:

### Option A: Enforce for All Functions (Recommended)

In `functions/index.js`:

```javascript
const { onCall } = require('firebase-functions/v2/https');

// Add to all callable functions
exports.myFunction = onCall({
  enforceAppCheck: true, // Require valid App Check token
  consumeAppCheckToken: true, // Consume token (prevent replay)
}, async (request) => {
  // Function logic
});
```

### Option B: Enforce Selectively

```javascript
exports.sensitiveFunction = onCall({
  enforceAppCheck: true,
}, async (request) => {
  // Sensitive logic
});

exports.publicFunction = onCall({
  enforceAppCheck: false, // Allow without App Check (not recommended)
}, async (request) => {
  // Public logic
});
```

---

## Step 5: Test App Check

### Development Testing

During development, use debug tokens:

1. Run your app in debug mode
2. Check logs for App Check debug token
3. Add debug token in Firebase Console:
   - App Check → Apps → Your App → Debug Tokens
   - Click **Add debug token**
   - Paste token → Save

### Production Testing

1. Build release version of your app
2. Test on real device
3. Verify requests succeed
4. Check Firebase Console → App Check → Metrics for verification

---

## Step 6: Monitor App Check Metrics

1. Go to Firebase Console → App Check
2. View metrics:
   - Verified requests (legitimate traffic)
   - Unverified requests (blocked traffic)
   - Invalid tokens (potential abuse)

---

## Troubleshooting

### "App Check verification failed"

**Solution**: Ensure you've added debug token for development builds

### "PERMISSION_DENIED" errors

**Solution**: Check that `enforceAppCheck: true` is set correctly and app has valid token

### Web app not working

**Solution**: Verify reCAPTCHA site key is correct and domain is whitelisted

---

## Security Best Practices

1. **Always enforce App Check in production**
2. **Use debug tokens only for development**
3. **Monitor blocked requests** for abuse patterns
4. **Rotate reCAPTCHA keys** periodically
5. **Set appropriate token consumption** (consumeAppCheckToken: true)

---

## Cost Implications

- **Android/iOS**: Free (Play Integrity / DeviceCheck)
- **Web**: reCAPTCHA v3 has usage limits
  - Free tier: 10K verifications/month
  - Enterprise: Paid tiers available

---

## Next Steps

After setup:
1. Deploy Cloud Functions with App Check enforcement
2. Test in staging environment
3. Monitor metrics for 1 week
4. Roll out to production gradually

**Estimated Setup Time**: 30-45 minutes
