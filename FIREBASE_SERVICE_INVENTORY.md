# Firebase & Google Cloud Service Inventory — Livora

**Project ID:** `application-livora`  
**Package:** `com.livora.app`  
**Audit date:** 2026-08-08  
**Scope:** Read-only repository analysis (no production changes)

This inventory lists every Firebase / Google Cloud service discovered in the Livora repository, with exact usage locations.

---

## Quick status legend

| Status | Meaning |
| ------ | ------- |
| **ACTIVE** | Used in production code paths |
| **DECLARED** | Dependency / docs present; not wired in runtime code |
| **UNUSED** | Not configured / not referenced |
| **INDIRECT** | Used because another Firebase product depends on it |

---

## 1. Firebase Core

| Item | Status | Details |
| ---- | ------ | ------- |
| Firebase project | ACTIVE | `.firebaserc` → `"default": "application-livora"` |
| FlutterFire options | ACTIVE | `lib/firebase_options.dart` (Android, iOS, macOS, Web, Windows) |
| Android config | ACTIVE | `android/app/google-services.json` |
| iOS config | ACTIVE | `ios/Runner/GoogleService-Info.plist` |
| Init | ACTIVE | `lib/main.dart` → `Firebase.initializeApp(...)` |
| Admin SDK | ACTIVE | `functions/index.js` → `admin.initializeApp(...)` |

**SDKs (pubspec.yaml):**
- `firebase_core: ^2.30.0`

---

## 2. Firebase Authentication

| Item | Status | Details |
| ---- | ------ | ------- |
| Phone OTP | ACTIVE | Primary auth — `lib/screens/auth/phone_verification.dart`, also phone re-verify in `lib/screens/profile/edit_profile.dart` |
| Google Sign-In | ACTIVE | `lib/screens/auth/authentication_options.dart` + `google_sign_in` |
| Session / UID | ACTIVE | Used across screens/services via `FirebaseAuth.instance` |
| Auth → Firestore profile | ACTIVE | Creates/updates `/users/{uid}` on first login |

**SDK:** `firebase_auth: ^4.19.0`

**Would break if removed:** All login/session flows, Cloud Function auth checks (`request.auth`), Firestore/RTDB security rules, payment ownership.

---

## 3. Cloud Firestore

| Item | Status | Details |
| ---- | ------ | ------- |
| Primary document DB | ACTIVE | Listings, users, payments, reports, config |
| Rules | ACTIVE | `firestore.rules` |
| Indexes | ACTIVE | `firestore.indexes.json` (~10 indexes) |
| Offline / streams | ACTIVE | Via `cloud_firestore` client snapshots & caches |

**SDK:** `cloud_firestore: ^4.17.5`

### Collections referenced in code

| Collection | Purpose | Key files |
| ---------- | ------- | --------- |
| `users` | Profiles, FCM token, wishlist, online status, membership fields | auth screens, profile, details, `user_repository.dart`, `membership_service.dart`, CF `sendChatNotification` |
| `users/{uid}/subscriptions` | Subscription history | `membership_service.dart`, `payment_service.js` |
| `users/{uid}/payment_history` | Payment history (rules) | `firestore.rules` |
| `listings` | Unified marketplace listings (`type`: room/hostel/service/flatmate) | forms, home, details, my_listings, free_listing, CF expiry + bundles |
| `promo_banners` | Home promo banners | `home_page.dart`, `banner_changing.dart`, `promo_banner_service.dart`, splash |
| `banners` | Banner docs (rules) | `firestore.rules` |
| `home_config` | Home configuration | `firestore.rules` |
| `plan_prices` + `day_wise_prices` | Listing plan pricing | listing forms, `profile_page.dart` |
| `premium_plans` | Premium plan catalog | `premium_plan_prompt_sheet.dart` |
| `payment_orders` | Razorpay order records | `payment_service.dart/.js`, `payment_status_screen.dart` |
| `transactions` | Transaction log | `payment_service.js` |
| `rate_limits` | Sliding-window rate limits | `rate_limiter.js`, client `rate_limit_service.dart` |
| `reports` | Content moderation | `report_handler.js`, `moderation_screen.dart` |
| `user_settings` | Notification / app settings | `firebase_api.dart`, `settings_page.dart` |
| `feedback` | User feedback | `settings_page.dart` |
| `moderation_queue` | Moderation queue (rules) | `firestore.rules` |
| `admin_audit_log` | Admin audit (rules) | `firestore.rules` |
| `chat_metadata` | Chat metadata (rules) | `firestore.rules` |
| Legacy: `room_listings`, `hostel_listings`, `service_listings`, `roomRequests` | Legacy collections still in rules + payment fulfillment | `firestore.rules`, `payment_service.js`, wishlist legacy reads |

**Would break if removed:** Marketplace, profiles, payments, moderation, pricing, bundles, rate limits.

---

## 4. Firebase Realtime Database (RTDB)

| Item | Status | Details |
| ---- | ------ | ------- |
| Chat messaging | ACTIVE | Monthly partitions `YYYY_MM` |
| Presence / FCM on RTDB users | ACTIVE | `database.rules.json` under `/users` |
| Rules | ACTIVE | `database.rules.json` |
| Export artifact | PRESENT | `application-livora-default-rtdb-export.json` (repo export; treat as sensitive data dump) |
| Database URL | ACTIVE | `https://application-livora-default-rtdb.firebaseio.com` |

**SDK:** `firebase_database: ^10.5.0`

**Key files:**
- `lib/services/optimized_chat_service.dart`
- `lib/screens/chat/chat_screen.dart`, `chat_list_screen.dart`
- `lib/api/firebase_api.dart`
- `functions/chat_cleanup.js`
- `docs/ADR/0002-realtime-database-chat-partitioning.md`

**Nodes:**
```
/chat_rooms/{roomId}/metadata
/chat_rooms/{roomId}/messages/{YYYY_MM}/{messageId}
/users/{userId}/fcmToken|online|lastSeen|notificationSettings
```

**Would break if removed:** Real-time chat, presence, chat cleanup cron, chat push trigger path.

---

## 5. Firebase Cloud Storage / GCS bucket

| Item | Status | Details |
| ---- | ------ | ------- |
| Listing / profile / banner image uploads | ACTIVE | `FirebaseStorageService` |
| Homepage Firestore bundles | ACTIVE | Written by `bundle_generator.js` to `bundles/homepage_bundle.json` |
| Chat archive | ACTIVE | `chat_cleanup.js` → `chat_archives/...` |
| Bucket name | ACTIVE | `application-livora.firebasestorage.app` (from google-services.json) |
| Storage security rules file | **MISSING in repo** | No `storage.rules` in `firebase.json` / workspace |
| CORS for Storage | PRESENT | `cors.json` (GET from `*` origin) |

**SDK:** `firebase_storage: ^11.7.7`

**Key files:**
- `lib/services/firebase_storage_service.dart`
- Listing forms (`list_room_form.dart`, `list_hostel_form.dart`, `list_service_form.dart`, `room_request_form.dart`)
- `lib/screens/profile/edit_profile.dart`, `my_listings.dart`
- `lib/screens/listings/banner_changing.dart`, `home_page.dart`
- `functions/bundle_generator.js`, `functions/chat_cleanup.js`

**Default upload folder:** `buddy_images/`

**Would break if removed:** Image upload/delete, bundle CDN URL serving, chat archives.

---

## 6. Cloud Functions for Firebase (v2 / Node.js 22)

| Item | Status | Details |
| ---- | ------ | ------- |
| Runtime | ACTIVE | Node 22, `functions/package.json` |
| Config | ACTIVE | `firebase.json` → `functions` source |
| Admin services used | ACTIVE | Firestore, RTDB, FCM, Storage |

### Exported functions

| Function | Trigger | Schedule / notes | Module |
| -------- | ------- | ---------------- | ------ |
| `sendChatNotification` | Callable | FCM push for chat | `index.js` |
| `deleteExpiredListings` | Scheduled | `15 0 * * *` UTC | `index.js` |
| `checkRateLimit` | Callable | Abuse prevention | `index.js` + `rate_limiter.js` |
| `getRateLimitStatus` | Callable | Abuse prevention | `index.js` + `rate_limiter.js` |
| `reportContent` | Callable | Moderation | `report_handler.js` |
| `getReports` | Callable | Admin moderation | `report_handler.js` |
| `createPaymentOrder` | Callable | Razorpay order | `payment_service.js` |
| `verifyPaymentSignature` | Callable | Client payment verify | `payment_service.js` |
| `handleRazorpayWebhook` | HTTP | Legacy webhook | `payment_service.js` |
| `handleRazorpayWebhookV2` | HTTP | Primary webhook | `payment_service.js` |
| `retryFailedFulfillments` | Scheduled | Payment retry | `payment_service.js` |
| `cleanupOldChatPartitions` | Scheduled | `0 3 1 * *` Asia/Kolkata | `chat_cleanup.js` |
| `generateHomepageBundle` | Scheduled | **`*/15 * * * *` Asia/Kolkata** (every 15 min) | `bundle_generator.js` |
| `generateBundleManual` | Callable | Admin/manual bundle | `bundle_generator.js` |

**Supporting modules:** `function_cache.js`, `validation_rules.js`, `schema_transform.js`

**Indirect GCP:** Cloud Functions v2 runs on **Cloud Run**, images in **Artifact Registry**, builds via **Cloud Build**, schedules via **Cloud Scheduler**, logs via **Cloud Logging**.

---

## 7. Firebase Cloud Messaging (FCM)

| Item | Status | Details |
| ---- | ------ | ------- |
| Device token registration | ACTIVE | `lib/api/firebase_api.dart` |
| Background handler | ACTIVE | `lib/main.dart` → `firebaseMessagingBackgroundHandler` |
| Local notification display | ACTIVE | `flutter_local_notifications` |
| Server send | ACTIVE | `admin.messaging()` in `sendChatNotification` |
| Token storage | ACTIVE | Firestore `users.fcmToken` (+ RTDB users node) |

**SDK:** `firebase_messaging: ^14.9.4`

---

## 8. Firebase Analytics

| Item | Status | Details |
| ---- | ------ | ------- |
| Dependency | DECLARED | `firebase_analytics: ^10.0.0` in `pubspec.yaml` |
| Runtime usage | **UNUSED in Dart code** | No `FirebaseAnalytics` / `logEvent` imports found under `lib/` |

---

## 9. Firebase App Check

| Item | Status | Details |
| ---- | ------ | ------- |
| Dependency | DECLARED | `firebase_app_check: ^0.2.1+7` |
| Setup docs | PRESENT | `docs/APP_CHECK_SETUP.md`, mentioned in `docs/SECURITY.md` / `ARCHITECTURE.md` |
| Runtime activation | **NOT WIRED** | No `FirebaseAppCheck.instance.activate` in `lib/main.dart` or elsewhere under `lib/` |
| Function enforcement | **NOT ENABLED** | Callables do not set `enforceAppCheck: true` in deployed code |

---

## 10. Firebase Hosting

| Item | Status | Details |
| ---- | ------ | ------- |
| Config in `firebase.json` | UNUSED | No `hosting` block |
| Flutter Web | PRESENT | `web/` Flutter web assets; hosting target not defined here |

---

## 11. Remote Config / Crashlytics / Performance / Extensions

| Service | Status | Evidence |
| ------- | ------ | -------- |
| Remote Config | UNUSED | No dependency / references |
| Crashlytics | UNUSED | No dependency / references |
| Firebase Performance Monitoring | UNUSED | Custom `PerformanceMonitorService` only (client-side) |
| Firebase Extensions | UNUSED | No `extensions` in `firebase.json` |
| Test Lab | UNUSED | No config |

---

## 12. Google Cloud services (indirect / billable)

| GCP service | Why present | Evidence |
| ----------- | ----------- | -------- |
| Cloud Run | CF v2 execution environment | Functions v2 |
| Artifact Registry | Function container images | Firebase CF deploy pipeline |
| Cloud Build | Function image builds on deploy | Firebase CF deploy pipeline |
| Cloud Scheduler | Cron triggers | `onSchedule` functions |
| Cloud Logging | Function/runtime logs | `firebase-functions/logger` |
| Cloud Storage (GCS) | Same bucket as Firebase Storage | Bundles + archives + media |
| Secret Manager (possible) | If secrets configured via Firebase secrets | Documented in `docs/ENV_VARIABLES.md` (`firebase functions:secrets:set`) |
| Identity Platform / Phone Auth SMS | Phone OTP delivery | Firebase Auth phone flows |
| Play Integrity (optional) | App Check provider if enabled in console | Docs only; code not activated |

---

## 13. Third-party services (non-Firebase)

| Service | Status | Where used | Purpose |
| ------- | ------ | ---------- | ------- |
| Razorpay | ACTIVE | `functions/payment_service.js`, `lib/services/payment_service.dart`, Razorpay platform bridges | Payments / webhooks |
| Google AdMob | ACTIVE | `google_mobile_ads`, `monetization_resolver.dart`, `main.dart` | Ads / rewarded Pro |
| Google Play Billing | ACTIVE | `in_app_purchase` | Mobile premium plans |
| Google Maps Flutter | ACTIVE | `google_maps_flutter` in map/search/listing forms | Maps UI |
| MapTiler | ACTIVE | `lib/api/maptiler_autocomplete.dart`, `MAPTILER_API_KEY` | Autocomplete / tiles |
| Cloudinary | DECLARED / PARTIAL | `cloudinary_public` in pubspec; URL optimization in `optimized_image_service.dart`; primary uploads use Firebase Storage | Image CDN/transforms (optional path) |
| Geolocator / GeoFlutterFire | ACTIVE | Location + geohash queries | Nearby search |

---

## 14. Environment / secrets inventory (locations only)

> Secrets are **not** printed here. Report existence and location only.

| Location | What it contains | Risk |
| -------- | ---------------- | ---- |
| `android/app/google-services.json` | Firebase Android client config (API key, project IDs, OAuth clients) | Client-restricted key; still should not be treated as server secret |
| `ios/Runner/GoogleService-Info.plist` | iOS Firebase client config | Same as above |
| `lib/firebase_options.dart` | Generated client Firebase options | Public client config |
| `functions/.env` | Documented for Razorpay secrets | `.gitignore` includes `.env`; file not confirmed present in workspace listing |
| Cloud Functions env / secrets | `RAZORPAY_KEY_ID`, `RAZORPAY_KEY_SECRET`, `RAZORPAY_WEBHOOK_SECRET`, `FIREBASE_DATABASE_URL` | Critical server secrets |
| Dart defines | `MAPTILER_API_KEY`, Cloudinary names/presets, AdMob unit IDs | Client-side keys |
| `application-livora-default-rtdb-export.json` | RTDB data export in repo | **Sensitive user/chat data risk if committed** |
| `docs/ENV_VARIABLES.md` | Example secret-looking placeholders | Docs may contain illustrative secrets — rotate if any were real |

---

## 15. Security rules & related config files

| File | Service |
| ---- | ------- |
| `firestore.rules` | Firestore |
| `firestore_rules_promo_banners.rules` | Partial / promo banner rules fragment |
| `database.rules.json` | RTDB |
| `firestore.indexes.json` | Firestore indexes |
| `cors.json` | Storage CORS |
| *(missing)* `storage.rules` | Storage rules not version-controlled in this repo |

---

## 16. CI/CD & Hosting deployment

| Item | Status |
| ---- | ------ |
| GitHub Actions / Cloud Build YAML in repo | **Not found** |
| Deploy mechanism | Manual / local `firebase deploy` (per `functions/package.json` scripts & docs) |

---

## 17. Client SDK import map (high-traffic files)

| Concern | Primary files |
| ------- | ------------- |
| Auth | `authentication_options.dart`, `phone_verification.dart`, `edit_profile.dart`, `splash_screen_wrapper.dart` |
| Firestore data | `optimized_data_service.dart`, `user_repository.dart`, listing forms, details screens, `membership_service.dart` |
| RTDB chat | `optimized_chat_service.dart`, chat screens |
| Storage | `firebase_storage_service.dart` + listing/profile/banner screens |
| Functions | `payment_service.dart`, `rate_limit_service.dart`, `firebase_api.dart` (chat notify), report dialog |
| FCM | `main.dart`, `firebase_api.dart`, `notification_handler_service.dart` |
| Ads | `monetization_resolver.dart`, rotating ad widgets |

---

## 18. Services explicitly NOT found

- Firebase Hosting config
- Firebase Extensions
- Crashlytics
- Remote Config
- BigQuery export wiring in code
- Static external IP references
- Custom VPC / Cloud NAT config in repo
- Cloud Armor / Load Balancer config in repo

---

*Companion documents: `FIREBASE_MIGRATION_AND_COST_AUDIT.md`, `MIGRATION_CHECKLIST.md`*
