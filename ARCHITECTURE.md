# System Architecture Document - Livora

This document describes the high-level system architecture, component responsibilities, data flow pipelines, state management, caching strategies, and security design of the **Livora** co-living and rental marketplace.

---

## 1. System Overview

Livora is built as a cloud-native, real-time application using a serverless architecture powered by Flutter on the client side and Google Cloud / Firebase on the backend.

```mermaid
flowchart TB
    subgraph Client Layer
        MobileApp[Flutter Mobile App - iOS & Android]
        WebApp[Flutter Web App - Browser]
    end

    subgraph CDN & Edge Layer
        Cloudinary[Cloudinary CDN - Image Optimization]
        MapTiler[MapTiler API - Vector Tiles]
    end

    subgraph Firebase Cloud Backend
        Auth[Firebase Authentication]
        AppCheck[Firebase App Check]
        Firestore[(Cloud Firestore - Core Document DB)]
        RTDB[(Realtime Database - Partitioned Chat)]
        FCM[Firebase Cloud Messaging]
        CF2[Cloud Functions v2 - Node.js 22]
    end

    subgraph External Integrations
        Razorpay[Razorpay Payment Gateway]
        AdMob[Google Mobile Ads - AdMob SDK]
    end

    MobileApp --> Auth
    WebApp --> Auth
    MobileApp --> AppCheck
    WebApp --> AppCheck
    
    MobileApp -->|Firestore Queries & Cache| Firestore
    WebApp -->|Firestore Queries| Firestore

    MobileApp -->|Realtime Chat Sync| RTDB
    WebApp -->|Realtime Chat Sync| RTDB

    MobileApp --> Cloudinary
    MobileApp --> MapTiler
    
    MobileApp -->|Callable Triggers| CF2
    WebApp -->|Callable Triggers| CF2

    CF2 -->|Admin SDK Reads/Writes| Firestore
    CF2 -->|Admin SDK Reads/Writes| RTDB
    CF2 -->|Push Notifications| FCM

    MobileApp -->|Ad Requests| AdMob
    MobileApp -->|Payment SDK| Razorpay
    Razorpay -->|Asynchronous Webhooks| CF2
```

---

## 2. Component Responsibilities

### Client Component (`lib/`)
- **UI Screens (`lib/screens/`)**: Presentational widgets for Onboarding, Auth, Marketplace Home, Unified Listings, Chat, Profile, and Payments.
- **Service Singletons (`lib/services/`)**: Centralized business logic encapsulation handling data caching, monetization rules, database synchronization, notifications, and analytics.
- **Data Models (`lib/models/`)**: Strongly typed Dart classes for data parsing (`User`, `ListingModel`, `ChatMessage`, `RazorpayOrder`, etc.).
- **Widgets (`lib/widgets/`)**: Modular, reusable UI elements (Listing Cards, Ad Banners, Shimmer Loaders, Notification Badges).

### Cloud Backend Component (`functions/`)
- **`index.js`**: Central Cloud Functions export catalog and global configuration (`maxInstances: 10`).
- **`payment_service.js`**: Handles Razorpay order creation (`createPaymentOrder`), payment signature verification (`verifyPaymentSignature`), and asynchronous webhook processing (`handleRazorpayWebhookV2`).
- **`chat_cleanup.js`**: Scheduled cron function (`0 2 1 * *`) to purge archived RTDB message partitions older than 90 days.
- **`bundle_generator.js`**: Scheduled cron function (`0 */6 * * *`) generating pre-aggregated homepage listing bundles saved in Firestore `bundles` collection.
- **`rate_limiter.js`**: Server-side sliding-window rate limiting tracking request velocity in Firestore `rate_limits` collection.
- **`report_handler.js`**: Content reporting and moderation service handling user report submissions and admin fetching.

---

## 3. Directory Responsibilities

| Directory | Primary Responsibility |
| :--- | :--- |
| [`lib/api/`](file:///c:/Users/Dipti/AndroidStudioProjects/livora-master/lib/api) | High-level API clients (e.g. `FirebaseApi` handling FCM registration, local notification channels, and device tokens). |
| [`lib/config/`](file:///c:/Users/Dipti/AndroidStudioProjects/livora-master/lib/config) | Application configuration tokens (e.g. `theme.dart`, color palettes, route maps). |
| [`lib/models/`](file:///c:/Users/Dipti/AndroidStudioProjects/livora-master/lib/models) | Serializers and deserializers matching Firestore document and RTDB JSON shapes. |
| [`lib/screens/`](file:///c:/Users/Dipti/AndroidStudioProjects/livora-master/lib/screens) | User interfaces organized by feature domain (`auth/`, `chat/`, `details/`, `home/`, `listings/`, `onboarding/`, `payment/`, `profile/`, `settings/`). |
| [`lib/services/`](file:///c:/Users/Dipti/AndroidStudioProjects/livora-master/lib/services) | Singletons orchestrating application state, local caches, network calls, rate limits, and membership access control. |
| [`lib/widgets/`](file:///c:/Users/Dipti/AndroidStudioProjects/livora-master/lib/widgets) | Reusable visual components and layout wrappers. |
| [`functions/`](file:///c:/Users/Dipti/AndroidStudioProjects/livora-master/functions) | Backend Cloud Functions v2 handling secure backend logic, cron schedules, and webhooks. |

---

## 4. End-to-End Data Flows

### 4.1 Authentication & Session Flow
```mermaid
sequenceDiagram
    autonumber
    actor User
    participant App as Flutter Client
    participant Auth as Firebase Auth
    participant Service as UserProvider / UserRepository
    participant FS as Firestore (/users)

    User->>App: Enter Phone / Click Google Sign In
    App->>Auth: Request Credential / OTP Verification
    Auth-->>App: Return UserCredential & ID Token
    App->>Service: Handle User Session (uid)
    Service->>FS: Check if /users/{uid} exists
    alt User Exists
        FS-->>Service: Return User Profile Document
    else New User
        Service->>FS: Create /users/{uid} Document (accountStatus: 'active', tier: 'free')
    end
    Service-->>App: Hydrate App Session
```

### 4.2 Unified Listing Creation Flow
```mermaid
sequenceDiagram
    autonumber
    actor User
    participant App as Flutter Client
    participant Rate as RateLimitService / Cloud Function
    participant Store as Cloudinary / Cloud Storage
    participant FS as Firestore (/listings)

    User->>App: Fill Listing Form (Property/Hostel/Service/Flatmate)
    App->>Rate: checkRateLimit(action: 'listings')
    Rate-->>App: Allowed: true
    User->>App: Attach Images
    App->>Store: Upload Images & Get Secure URLs
    App->>FS: Write to /listings Collection (type, location, geohash, visibility: true)
    FS-->>App: Return Document ID
    App-->>User: Show Creation Success UI
```

### 4.3 Realtime Chat Messaging & Partitioning Flow
```mermaid
sequenceDiagram
    autonumber
    actor Sender
    participant App as Sender App
    participant RTDB as Realtime Database
    participant CF as Cloud Function (sendChatNotification)
    participant FCM as Firebase Cloud Messaging
    actor Recipient

    Sender->>App: Type & Send Message
    App->>RTDB: Write to /chat_rooms/{roomId}/messages/{YYYY_MM}/{msgId}
    App->>RTDB: Update /chat_rooms/{roomId}/metadata (lastMessage, timestamp)
    RTDB-->>App: Instant Local Ack (Sub-second sync)
    App->>CF: Call sendChatNotification(receiverId, message, chatRoomId)
    CF->>CF: Check if Recipient is Online & in Room
    alt Recipient Offline / Out of Room
        CF->>FCM: Send FCM Notification Payload
        FCM-->>Recipient: Display Push Notification
    else Recipient Online in Room
        CF-->>App: Skip Notification (User is actively chatting)
    end
```

### 4.4 Razorpay Webhook Payment Flow
```mermaid
sequenceDiagram
    autonumber
    actor User
    participant App as Flutter Client
    participant CF as Cloud Function (createPaymentOrder)
    participant Razorpay as Razorpay API
    participant Webhook as Cloud Function (handleRazorpayWebhookV2)
    participant FS as Firestore (/user_membership & /orders)

    User->>App: Select Subscription Plan
    App->>CF: Call createPaymentOrder({planId, amount})
    CF->>Razorpay: POST /v1/orders
    Razorpay-->>CF: Return razorpayOrderId
    CF-->>App: Return Order Details
    App->>User: Launch Native Razorpay Checkout Modal
    User->>Razorpay: Complete Payment (Card/UPI/NetBanking)
    Razorpay-->>Webhook: Asynchronous HTTP POST Webhook (payment.captured)
    Webhook->>Webhook: Validate HMAC-SHA256 Signature using Webhook Secret
    Webhook->>FS: Read /orders/{orderId} (Check Idempotency)
    Webhook->>FS: Write /orders/{orderId} (status: 'fulfilled')
    Webhook->>FS: Update /user_membership/{userId} (tier, validUntil)
    Webhook-->>Razorpay: Return 200 OK
```

---

## 5. State Management & Architecture Pattern

Livora implements a **Service-Repository Architecture Pattern**:

- **Repository Layer (`user_repository.dart`)**: Single point of truth for fetching user profiles, handling local persistence via `shared_preferences`, and caching user roles.
- **Service Layer (`optimized_data_service.dart`, `optimized_chat_service.dart`, `monetization_resolver.dart`)**: State holders managing stream subscriptions, memory caches, and network sync. UI components subscribe to streams or call service methods directly.
- **Client Caching**: Firestore's offline cache (`snapshots()`) combined with memory maps (`Map<String, ListingModel>`) prevents redundant reads and reduces backend query fees by up to 65%.

---

## 6. Caching & Performance Optimization

1. **Pre-Aggregated Bundles (`bundle_generator.js`)**: A scheduled backend function compiles top active listings into static bundles stored under `bundles/homepage_bundle`. The app reads a single document on startup instead of executing complex multi-field queries.
2. **Function In-Memory Caching (`function_cache.js`)**: Cloud Functions cache active FCM tokens and user flags in node memory with a 5-minute TTL to reduce Firestore document reads during message bursts.
3. **Image Optimization (`optimized_image_service.dart`)**: Images are uploaded via Cloudinary with dynamic transformation parameters (`q_auto,f_auto,w_800`) and rendered on client devices using `cached_network_image`.

---

## 7. Logging, Monitoring & Error Handling

- **Client Side**: Handled via `PerformanceMonitorService` tracking network latency, image render timing, and user actions. Exceptions are logged cleanly to console and captured during production builds.
- **Backend Side**: Built on `firebase-functions/logger` emitting structured JSON logs. All Cloud Function operations include execution time logging (`Date.now() - startTime`) and detailed error stack traces.

---

## 8. Scalability Considerations

- **Chat Scalability**: RTDB Monthly Partitioning (`YYYY_MM`) ensures single nodes never exceed 1,000 items, keeping Realtime Database indexing overhead constant regardless of total message volume.
- **Cloud Functions Scalability**: All HTTPS functions define `maxInstances: 10` (or `maxInstances: 5` for rate limiters) to control execution billing spikes and avoid cold start storms.
