# Feature Modules Breakdown - Livora

This document provides functional and technical breakdowns for every primary feature module implemented in the Livora repository.

---

## 1. Feature: Unified Marketplace Listings

### Purpose
Allows users to discover, filter, and publish listings across 4 distinct categories: Room Rentals, PG/Hostels, Student Services, and Flatmate Searches.

### Main Files
- Entry Point: `lib/screens/listings/unified_listings_screen.dart`
- Details Screen: `lib/screens/details/property_details.dart`, `hostelpg_details.dart`, `service_details.dart`
- Form Screens: `lib/screens/listings/create_unified_listing.dart`
- Service Singleton: [`lib/services/optimized_data_service.dart`](file:///c:/Users/Dipti/AndroidStudioProjects/livora-master/lib/services/optimized_data_service.dart)
- Data Model: [`lib/models/listing_model.dart`](file:///c:/Users/Dipti/AndroidStudioProjects/livora-master/lib/models/listing_model.dart)

### Business Logic & Database Interaction
- Writes to single `/listings` Firestore collection with `type` discriminator (`'room'`, `'hostel'`, `'service'`, `'flatmate'`).
- Supports radius search using `geoflutterfire2` geohash indices.
- Validates user listing quotas against `FreeListingService` and `MonetizationResolver` before publication.

---

## 2. Feature: Realtime Chat & Message Partitioning

### Purpose
Facilitates direct messaging between prospective tenants and landlords or roommates with instant delivery and background push notifications.

### Main Files
- Entry Screen: [`lib/screens/chat/chat_screen.dart`](file:///c:/Users/Dipti/AndroidStudioProjects/livora-master/lib/screens/chat/chat_screen.dart)
- Chat List Screen: `lib/screens/chat/chat_list_screen.dart`
- Service Singleton: [`lib/services/optimized_chat_service.dart`](file:///c:/Users/Dipti/AndroidStudioProjects/livora-master/lib/services/optimized_chat_service.dart)
- Cloud Function: `sendChatNotification` in [`functions/index.js`](file:///c:/Users/Dipti/AndroidStudioProjects/livora-master/functions/index.js)

### Business Logic & Database Interaction
- Listens to Firebase Realtime Database node `/chat_rooms/{roomId}/messages/{YYYY_MM}`.
- Formats messages with timestamp and sender ID. Automatically updates room `metadata` with last message preview.
- Triggers `sendChatNotification` Cloud Function to dispatch FCM push notifications if receiver is offline.

---

## 3. Feature: Monetization & Membership Engine

### Purpose
Executes Livora's Phased Monetization Strategy (v1.0), prioritizing initial liquidity and user acquisition through an ad-supported freemium model (*"Earn your first premium experience instead of paying for it"*) before transitioning into paid boosts, subscriptions, marketplaces, and ecosystem services.

### Main Files
- Monetization Strategy Doc: [`docs/AD_MONETIZATION_ROADMAP.md`](file:///c:/Users/Dipti/AndroidStudioProjects/livora-master/docs/AD_MONETIZATION_ROADMAP.md)
- Implementation Architecture: [`AD_MONETIZATION_IMPLEMENTATION.md`](file:///c:/Users/Dipti/AndroidStudioProjects/livora-master/AD_MONETIZATION_IMPLEMENTATION.md)
- Monetization Resolver: [`lib/services/monetization_resolver.dart`](file:///c:/Users/Dipti/AndroidStudioProjects/livora-master/lib/services/monetization_resolver.dart)
- Membership Service: [`lib/services/membership_service.dart`](file:///c:/Users/Dipti/AndroidStudioProjects/livora-master/lib/services/membership_service.dart)
- Payment Service: [`lib/services/payment_service.dart`](file:///c:/Users/Dipti/AndroidStudioProjects/livora-master/lib/services/payment_service.dart)
- Checkout Screen: `lib/screens/payment/payment_screen.dart`
- Cloud Function Webhook: `handleRazorpayWebhookV2` in `functions/payment_service.js`

### Business Logic & Phased Rollout Architecture
- **Phase 1 (Ad-Supported Freemium Launch)**:
  - **Default Free Tier**: 1 active listing (7-day validity) granted upon watching 1 rewarded video ad. Standard search ranking and chat functionality included.
  - **Rewarded Livora Pro Trial**: Watching a 30s ad unlocks 7 days of Livora Pro benefits (ad-free, Priority Listing badge, faster approval, precision Pro features). Strictly rate-limited to 1 unlock every 14 days.
  - **Ad Engine & Guardrails**: Banner ads in bottom nav/search, Native ads (1 per 8 listings), and Rewarded ads for listing creation / Pro trial. Active Pro users see zero ads. Wrapped with `if (!kIsWeb)` platform guards.
  - **Search Ranking Order**: 1. Sponsored Listings (future) → 2. Paid Pro (future) → 3. Rewarded Pro → 4. Verified Listings.
  - **Abuse Prevention**: Device fingerprinting, account/email/mobile OTP verification, 14-day Pro cooldown, duplicate listing detection, AI-based spam filtering.
- **Phase 2 (Premium Boosts)**: One-time purchases for Featured Listings (3/7/30 days), Urgent Tags, Homepage Spotlights, and Search Boosts after reaching 5,000–10,000 active listings.
- **Phase 3 (Subscription Plans)**: Livora Pro for landlords (unlimited listings, analytics, ad-free) and Livora Business for PG/Hostel operators/brokers (team accounts, bulk upload, portfolio pages).
- **Phase 4 (Service Marketplace)**: Local vendor listings (electricians, plumbers, tiffin, laundry, movers, broadband) via subscriptions and pay-per-lead.
- **Phase 5 (Verification Services)**: Paid trust badges for Verified Owner, Property, Business, Identity, and Background Verification.
- **Phase 6 (Comprehensive Rental Ecosystem)**: Rent payments, digital agreements, security deposit financing, tenant verification, credit reports, and utility setup.

---

## 4. Feature: FCM Push Notifications & Background Handling

### Purpose
Delivers push notifications for chat messages, payment receipts, and system announcements even when the application is terminated.

### Main Files
- API Helper: [`lib/api/firebase_api.dart`](file:///c:/Users/Dipti/AndroidStudioProjects/livora-master/lib/api/firebase_api.dart)
- Notification Service: [`lib/services/notification_handler_service.dart`](file:///c:/Users/Dipti/AndroidStudioProjects/livora-master/lib/services/notification_handler_service.dart)
- Background Handler: `firebaseMessagingBackgroundHandler` in [`lib/main.dart`](file:///c:/Users/Dipti/AndroidStudioProjects/livora-master/lib/main.dart)

### Business Logic & Database Interaction
- Requests notification permissions on startup.
- Obtains FCM device token and saves to `/users/{userId}/fcmToken` in Firestore and RTDB.
- Handles foreground notifications via `flutter_local_notifications` high-priority channel `chat_notifications`.

---

## 5. Feature: Location & Geolocation Filtering

### Purpose
Enables users to search listings within a specific radius around their current location or selected campus.

### Main Files
- Map Screen: `lib/screens/home/map_view_screen.dart`
- Map Tile Provider: MapTiler vector tiles via `flutter_map` package (`latlong2`).
- Location Service: `geolocator` and `geoflutterfire2`.

### Business Logic & Database Interaction
- Obtains user GPS coordinates via `geolocator`.
- Queries Firestore using `geoflutterfire2` bounding box ranges, retrieving listings within 5km–25km radius.
