# Environment Variables & Configuration Guide - Livora

This document details all environment variables, secret keys, API credentials, and configuration flags across the Flutter app, Firebase project setup, and Node.js Cloud Functions runtime.

---

## 1. Backend Environment Variables (Cloud Functions)

Configured in `functions/.env` or set via Firebase CLI (`node scripts/set-secret.js staging <NAME>`). The secrets below share one Secret Manager entry, `APP_SECRETS`.

| Variable Name | Required | Default Value | Example Value | Purpose & Security Considerations |
| :--- | :--- | :--- | :--- | :--- |
| `FIREBASE_DATABASE_URL` | Yes | Taken from the running project | `https://<project>-default-rtdb.firebaseio.com` | Firebase Realtime Database instance URL. Used by Cloud Admin SDK for chat & presence operations. |
| `RAZORPAY_KEY_ID` | Yes | None | `rzp_test_xxxxxxxx` | Public Razorpay key id. Stored as a Functions **string param / `.env`** (`defineString`), not Secret Manager. |
| `RAZORPAY_KEY_SECRET` | Yes | None | `from the Razorpay dashboard` | **CRITICAL SECRET** in `APP_SECRETS`. Private key for order generation and signature verification. |
| `RAZORPAY_WEBHOOK_SECRET` | Yes | None | `chosen when creating the webhook` | **CRITICAL SECRET** in `APP_SECRETS`. HMAC secret for `handleRazorpayWebhookV2`. |
| `FREE_LISTING_PHONE_KEY` | Yes | None | 32 random bytes, different in each project | **CRITICAL SECRET** in `APP_SECRETS`. Scrambles phone numbers that used their free listing. Never change it: every number could claim again. |

---

## 2. Frontend Configuration Variables (Flutter App)

`APP_ENV` chooses the Firebase project (`lib/config/environment.dart`). It defaults to `staging`; `production` works in release builds only.

Configured via Dart environment defines (`--dart-define`) or `lib/config/env_config.dart`.

| Variable / Key | Required | Example Value | Description & Location |
| :--- | :--- | :--- | :--- |
| `MAPTILER_API_KEY` | Yes | `get_your_own_OpENaI...` | Vector map tile key for MapTiler maps rendered in `flutter_map`. Configured in `lib/config/map_config.dart`. |
| `CLOUDINARY_CLOUD_NAME` | Yes | `livora-cloud` | Cloudinary account identifier for image optimization and uploads. |
| `CLOUDINARY_UPLOAD_PRESET` | Yes | `livora_listings_preset` | Unsigned upload preset string. |
| `ADMOB_ANDROID_BANNER_ID` | Yes | `ca-app-pub-3940256099942544/6300978111` | Test or production AdMob Banner Unit ID for Android (`lib/services/monetization_resolver.dart`). |
| `ADMOB_ANDROID_INTERSTITIAL_ID` | Yes | `ca-app-pub-3940256099942544/1033173712` | Test or production AdMob Interstitial Unit ID for Android. |
| `ADMOB_IOS_BANNER_ID` | Yes | `ca-app-pub-3940256099942544/2934735716` | AdMob Banner Unit ID for iOS. |

---

## 3. Platform Configuration Files

- **Android**: `android/app/google-services.json` (Firebase configuration object containing API keys, project IDs, and OAuth client IDs).
- **iOS**: `ios/Runner/GoogleService-Info.plist` (Apple Firebase configuration dictionary).
- **Firebase CLI Target**: Aliases in `.firebaserc`. There is no default project; deploy with `node scripts/deploy.js <environment> <what>`.

---

## 4. Security Rules & Secret Handling

> [!CAUTION]
> **Never commit production private keys to version control!**
> Ensure `.env`, `google-services.json`, and `GoogleService-Info.plist` files containing secret keys are included in `.gitignore`.
