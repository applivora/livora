# AI Agent Context & Repository Map - Livora

> **Notice for AI Coding Agents**: This document provides concentrated context, structural maps, business rules, design patterns, critical files, and technical constraints to enable precise, zero-churn code navigation and modifications.

---

## 1. Project Purpose & Core Domain
Livora is a student/co-living marketplace application enabling users to search, publish, and monetize room rentals, hostels/PGs, roommate searches, and localized student services.

---

## 2. Architecture & Tech Stack Summary
- **Frontend**: Flutter (Dart `^3.7.2`), Target platforms: Android, iOS, Web.
- **State & Service Layer**: Singleton services in `lib/services/` managing stream caching and local state.
- **Database Architecture**:
  - **Cloud Firestore**: Primary document database for users, unified listings, orders, reports, rate limits, and bundles.
  - **Firebase Realtime Database (RTDB)**: Realtime chat message delivery with monthly partitioning (`chat_rooms/{roomId}/messages/{YYYY_MM}/{messageId}`).
- **Backend Runtime**: Firebase Cloud Functions v2 (Node.js 22, Express/v2 HTTPS and Scheduled Cron triggers).
- **Payment & Monetization**: Native Razorpay SDK bridge, Web Razorpay JS bridge, In-App Purchase (`in_app_purchase`), Google Mobile Ads (AdMob SDK).

---

## 3. Repository Map & Critical Files

```
livora-master/
├── lib/
│   ├── main.dart                             # [CRITICAL] Main app bootstrap & background FCM entry
│   ├── api/
│   │   └── firebase_api.dart                 # [CRITICAL] FCM device registration & local notifications
│   ├── models/
│   │   ├── user.dart                         # User profile model
│   │   ├── listing_model.dart                # Unified listing data transfer object
│   │   └── chat_message.dart                 # Chat message serializer
│   ├── services/
│   │   ├── optimized_data_service.dart       # [CRITICAL] Firestore listings read/write & cache singleton
│   │   ├── optimized_chat_service.dart       # [CRITICAL] RTDB chat stream & message partitioning
│   │   ├── monetization_resolver.dart        # [CRITICAL] AdMob and membership tier resolution
│   │   ├── membership_service.dart           # Subscription plans & active user status
│   │   ├── user_repository.dart              # User profile persistence & SharedPreferences cache
│   │   ├── rate_limit_service.dart           # Client rate limit wrapper
│   │   └── payment_service.dart              # Client side payment bridge
│   ├── screens/
│   │   ├── home/home_page.dart               # Core marketplace dashboard
│   │   ├── listings/unified_listings_screen.dart # Filterable listings list/grid
│   │   ├── chat/chat_screen.dart             # Realtime messaging interface
│   │   ├── payment/payment_screen.dart       # Membership plan checkout screen
│   │   └── profile/my_listings.dart          # User-managed listings dashboard
│   └── widgets/                              # Modular UI cards & components
├── functions/                                # Cloud Functions v2 Backend
│   ├── index.js                              # [CRITICAL] Cloud functions export registry & global options
│   ├── payment_service.js                    # [CRITICAL] Razorpay orders & webhook signature verification
│   ├── chat_cleanup.js                       # Cron partition cleaner
│   ├── bundle_generator.js                   # Cron homepage bundle generator
│   ├── rate_limiter.js                       # Sliding window rate limit checker
│   └── report_handler.js                     # Content moderation submission/fetcher
├── database.rules.json                       # [CRITICAL] Realtime Database security rules
├── firestore.rules                           # [CRITICAL] Firestore security rules
└── firestore.indexes.json                    # Firestore composite indexes definition
```

---

## 4. Key Business Rules & Design Constraints

### Business Rule 1: Unified Listings Model
All 4 categories (Room, Hostel, Service, Flatmate) are stored in the single `/listings` Firestore collection.
- Discrimination is done via the `type` field (`'room'`, `'hostel'`, `'service'`, `'flatmate'`).
- Detailed metadata resides in the `typeData` Map field.

### Business Rule 2: Message Partitioning in RTDB
Chat messages must NEVER be stored at root `/chat_rooms/{roomId}/messages/{messageId}`.
- Messages must always be appended under monthly subkeys: `/chat_rooms/{roomId}/messages/{YYYY_MM}/{messageId}`.
- Maximum message size is strictly validated at database level to `<= 5000` characters.

### Business Rule 3: Monetization Strategy & AdMob Guardrails
- **Phased Strategy (v1.0)**: Guided by *"Earn your first premium experience instead of paying for it"*. See [`docs/AD_MONETIZATION_ROADMAP.md`](file:///c:/Users/Dipti/AndroidStudioProjects/livora-master/docs/AD_MONETIZATION_ROADMAP.md) and [`AD_MONETIZATION_IMPLEMENTATION.md`](file:///c:/Users/Dipti/AndroidStudioProjects/livora-master/AD_MONETIZATION_IMPLEMENTATION.md).
- **Phase 1 Rewarded Ad Model**: New users must watch 1 rewarded video ad to publish their initial listing (7-day validity). Users can watch a 30s ad to unlock 7 days of Livora Pro (ad-free, Priority Listing badge, faster approval). Cooldown: max 1 Pro unlock per 14 days.
- **Search Ranking Logic**: 1. Sponsored Listings → 2. Paid Pro → 3. Rewarded Pro → 4. Verified Listings (sorted by relevance, distance, freshness, quality score).
- **AdMob Platform Guards**: AdMob features (`google_mobile_ads`) MUST be wrapped with `if (!kIsWeb)` guards to prevent Web runtime exceptions. No forced browsing ads; active Pro users see zero ads.
- **Abuse Prevention**: Device fingerprinting, mobile OTP, email verification, 14-day Pro cooldown, duplicate listing & AI spam detection.

### Business Rule 4: Payment Idempotency
- All Razorpay webhooks processed by `handleRazorpayWebhookV2` write a transaction log to `/orders/{orderId}` before upgrading `/user_membership/{userId}`.
- Repeated webhook events for the same `orderId` must return HTTP 200 without executing redundant DB updates.

---

## 5. Files Under Strict Protection (Do-Not-Modify Care Required)

1. **`lib/firebase_options.dart`**: Auto-generated by FlutterFire CLI. Do not manually edit.
2. **`firestore.rules` & `database.rules.json`**: Security contracts. Any field name changes in models must be mirrored here to prevent database operation rejections.
3. **`functions/index.js`**: Backend export catalog. Modifying exported function signatures breaks client compatibility and deployed webhooks.

---

## 6. Technical Debt & Known Limitations

- **Legacy Dart Imports**: The codebase transitions package namespace from `buddy` to `livora`. When importing new files, maintain consistent package naming.
- **Edit Screen Placeholders**: Deprecated individual edit screens (`edit_hostelpg.dart`, `edit_property.dart`) have been consolidated into unified flows; maintain placeholder routes for backward compatibility.
- **Client Cache TTL**: `OptimizedDataService` holds an in-memory listing cache. Clear memory caches on logout to avoid cross-account data leaking.

---

## 7. AI Decision-Making Guidelines

- **Search Before Creation**: Before creating helper functions, search `lib/services/` and `lib/utils/` to reuse existing utilities.
- **Always Inspect Error Logs**: Base diagnostics strictly on full error tracebacks.
- **Preserve Null Safety**: Maintain non-nullable types and avoid forced unwrap `!` operators without explicit null verification.
