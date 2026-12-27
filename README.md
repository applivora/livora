# Livora - Modern Co-Living & Rental Marketplace

Livora is a high-performance cross-platform mobile and web application built with Flutter and Firebase. It serves as a unified marketplace for students, young professionals, and property owners to search, list, and monetize room rentals, hostels/PGs, roommate searches, and student-focused local services.

---

## 🚀 System Architecture Overview

```mermaid
graph TD
    Client[Flutter App - iOS/Android/Web]
    Auth[Firebase Auth - Phone / Google]
    Firestore[(Cloud Firestore - Unified Listings)]
    RTDB[(Realtime Database - Partitioned Chat)]
    Storage[Cloudinary / Cloud Storage - Media]
    CF[Firebase Cloud Functions v2 - Node.js 22]
    Razorpay[Razorpay Gateway - Payments & Webhooks]
    AdMob[Google Mobile Ads / AdMob]
    FCM[Firebase Cloud Messaging]

    Client -->|Authenticate| Auth
    Client -->|Read/Write Listings & Users| Firestore
    Client -->|Realtime Chat Messages| RTDB
    Client -->|Upload Images| Storage
    Client -->|Callable Cloud Functions| CF
    Client -->|View Banner/Interstitial Ads| AdMob
    CF -->|Send Push Notifications| FCM
    CF -->|Verify Signatures & Deliver Memberships| Firestore
    Razorpay -->|HTTP Webhook Notifications| CF
```

---

## ✨ Features Overview

### 🏡 Unified Marketplace Listings
- **4 Distinct Categories**: Properties (Flats/Apartments), Hostel/PG, Services, and Flatmates.
- **Unified Firestore Model**: Stored in a single `listings` Firestore collection with dynamic `typeData` attributes and geo-hashing (`geoflutterfire2`).
- **Geo-Location & Interactive Maps**: MapTiler integration via `flutter_map` and Google Maps for radius-based search.

### 💬 Realtime Messaging & Chat Partitioning
- **Ultra-Fast RTDB Chat**: Realtime Database backend supporting sub-second message delivery.
- **Monthly Message Partitioning**: Messages grouped under `{roomId}/messages/{YYYY_MM}/{messageId}` to ensure high read/write scalability and low memory overhead.
- **Background Cloud Notifications**: `sendChatNotification` Cloud Function triggers FCM notifications when the recipient is offline.

### 💳 Monetization & Phased Revenue Strategy
- **Phased Growth Strategy**: Guided by *"Earn your first premium experience instead of paying for it"*, maximizing liquidity via ad-supported freemium before introducing paid tiers.
- **Rewarded Ad Model (Phase 1)**: First property listing requires watching 1 rewarded video ad (7-day validity). Users can unlock 7 days of Livora Pro trial by watching a 30s ad (14-day cooldown).
- **Google Mobile Ads & Internal Banners**: Policy-compliant banner and native ad rotation (1 per 8 listings) for free users; ad-free experience for active Pro/Lister users.
- **Native Razorpay & Subscriptions (Phases 2–3)**: Premium boosts (Featured, Urgent, Spotlight) and monthly tiers (Livora Pro for landlords, Livora Business for PGs/Hostels).
- **Ecosystem Expansion (Phases 4–6)**: Service marketplace, verified badges, rent payments, digital agreements, and tenant verification.
- **Asynchronous Webhook Fulfillment**: `handleRazorpayWebhookV2` Cloud Function guarantees idempotent transaction processing and membership upgrades.

### 🛡️ Abuse Prevention & Security
- **Firebase App Check**: Protection against unauthorized API access and bot traffic.
- **Server-Side Rate Limiting**: `checkRateLimit` Cloud Function limiting listing creations, subscriptions, and messaging velocity.
- **Content Reporting**: Built-in user content reporting system with admin review workflows.

---

## 🛠️ Tech Stack

| Domain | Technology / Library |
| :--- | :--- |
| **Frontend Framework** | [Flutter](https://flutter.dev) (Dart `^3.7.2`) |
| **Authentication** | Firebase Auth (Phone OTP, Google Sign-In) |
| **Database** | Cloud Firestore (Document Database), Firebase Realtime Database (RTDB) |
| **Backend & Cloud Functions** | Firebase Cloud Functions v2 (Node.js 22, Express/v2 HTTPS & Schedule Triggers) |
| **Monetization & Ads** | Google Mobile Ads (`google_mobile_ads`), Razorpay Payment Gateway, `in_app_purchase` |
| **Maps & Location** | MapTiler vector tiles (`flutter_map`, `latlong2`), `google_maps_flutter`, `geoflutterfire2` |
| **Media Storage** | Cloudinary (`cloudinary_public`) & Firebase Cloud Storage |
| **Push Notifications** | Firebase Cloud Messaging (FCM) & `flutter_local_notifications` |
| **Animations & UI** | Lottie (`lottie`), Google Fonts, Shimmer loading indicators, Animations package |

---

## 📂 Project Structure

```
livora-master/
├── android/                  # Android native project files & platform channels
├── ios/                      # iOS native project files & platform channels
├── web/                      # Web entry point & JavaScript payment wrappers
├── functions/                # Firebase Cloud Functions v2 (Node.js 22 source code)
│   ├── index.js              # Cloud Functions entry point & export definitions
│   ├── payment_service.js    # Razorpay order generation & webhook processing
│   ├── chat_cleanup.js       # Monthly RTDB chat partition cleanup cron job
│   ├── bundle_generator.js   # Homepage bundle generator function
│   ├── rate_limiter.js       # Server-side sliding window rate limiting
│   └── report_handler.js     # Abuse prevention content reporting service
├── lib/                      # Flutter core application codebase
│   ├── main.dart             # Application initialization & main entry point
│   ├── api/                  # API clients (FirebaseApi FCM helper)
│   ├── config/               # Theme tokens, routes, and global app configuration
│   ├── models/               # Data transfer objects (User, Listing, Chat, Payment)
│   ├── screens/              # UI Screen widgets (Auth, Home, Listings, Chat, Profile, Payment)
│   ├── services/             # Business logic & repository singletons
│   ├── utils/                # Date formatters, validation helpers, location utilities
│   └── widgets/              # Reusable UI components & custom cards
├── docs/                     # Comprehensive modular project documentation
│   ├── AD_MONETIZATION_ROADMAP.md # Strategic multi-phase monetization roadmap (v1.0)
│   ├── API.md                # Cloud Functions API reference guide
│   ├── DATABASE.md           # Firestore & RTDB schemas, indexes, and security rules
│   ├── FUNCTIONS.md          # Cloud Functions v2 architecture and triggers
│   ├── SECURITY.md           # Auth, App Check, Rate Limiting & Webhook security
│   ├── FEATURES.md           # Deep dive into functional modules
│   ├── ENV_VARIABLES.md      # Full environment configuration guide
│   └── ADR/                  # Architecture Decision Records
├── database.rules.json       # Firebase Realtime Database security rules
├── firestore.rules           # Cloud Firestore security rules
├── firestore.indexes.json    # Cloud Firestore composite indexes definition
├── pubspec.yaml              # Flutter dependencies and asset registrations
└── README.md                 # Primary project documentation
```

---

## 💻 Local Setup & Installation

### Prerequisites
- [Flutter SDK](https://docs.flutter.dev/get-started/install) (`>= 3.29.0`)
- [Node.js](https://nodejs.org/) (`>= 22.0.0` for Cloud Functions)
- [Firebase CLI](https://firebase.google.com/docs/cli) (`npm install -g firebase-tools`)
- Android Studio / Xcode (for mobile emulator testing)

### 1. Clone & Install Dependencies
```bash
# Clone the repository
git clone https://github.com/Parth4613/livora-master.git
cd livora-master

# Install Flutter dependencies
flutter pub get

# Install Cloud Functions dependencies
cd functions
npm install
cd ..
```

### 2. Configure Environment Secrets
Create local configuration files if missing. Refer to [`docs/ENV_VARIABLES.md`](file:///c:/Users/Dipti/AndroidStudioProjects/livora-master/docs/ENV_VARIABLES.md) for full secret descriptions.

### 3. Run the Development Server
```bash
# Launch Flutter on connected device or emulator
flutter run

# Launch Flutter on Web
flutter run -d chrome

# Launch Firebase Emulators (optional for local backend testing)
firebase emulators:start
```

---

## 🧪 Testing, Linting & Verification

```bash
# Run Flutter static analysis
flutter analyze

# Run Flutter unit and widget tests
flutter test

# Test the security rules and payment functions on local emulators (made-up data)
cd functions && npm run test:emulator

# Run ESLint on Cloud Functions backend
cd functions
npm run lint
```

---

## 🚢 Deployment Workflow

```bash
# Runs the tests, then asks for the project ID before deploying.
# Production also needs the main branch with everything committed.
node scripts/deploy.js staging firestore:rules
node scripts/deploy.js staging functions

# Build Android APK / App Bundle
flutter build appbundle --release

# Build Web Bundle
flutter build web --release
```

---

## ❓ Troubleshooting & Known Limitations

- **AdMob Web Incompatibility**: AdMob ads are automatically disabled on Web platforms (`kIsWeb`) to prevent runtime crashes.
- **Razorpay Platform Channel**: On Web, Razorpay uses a direct JavaScript SDK bridge, while Android and iOS utilize native SDK bridges.
- **FCM Foreground Notifications**: On iOS, APNs payload configurations require background modes to be active in Xcode.

---

## 📚 Standard Documentation Map

| Document | Description |
| :--- | :--- |
| [ARCHITECTURE.md](file:///c:/Users/Dipti/AndroidStudioProjects/livora-master/ARCHITECTURE.md) | High-level system architecture, data flows, and design patterns |
| [DEVELOPMENT.md](file:///c:/Users/Dipti/AndroidStudioProjects/livora-master/DEVELOPMENT.md) | Coding guidelines, branch strategy, PR checklist, and step-by-step feature guides |
| [AI_CONTEXT.md](file:///c:/Users/Dipti/AndroidStudioProjects/livora-master/AI_CONTEXT.md) | AI Agent reference context, critical files, business rules, and technical debt |
| [docs/API.md](file:///c:/Users/Dipti/AndroidStudioProjects/livora-master/docs/API.md) | Full API reference for backend callable functions and webhooks |
| [docs/DATABASE.md](file:///c:/Users/Dipti/AndroidStudioProjects/livora-master/docs/DATABASE.md) | Database schemas, security rules, indexes, and partitioning models |
| [docs/FUNCTIONS.md](file:///c:/Users/Dipti/AndroidStudioProjects/livora-master/docs/FUNCTIONS.md) | Cloud Functions v2 implementations, cron schedules, and triggers |
| [docs/SECURITY.md](file:///c:/Users/Dipti/AndroidStudioProjects/livora-master/docs/SECURITY.md) | Auth flows, App Check, HMAC signature verification, and rate limiting |
| [docs/FEATURES.md](file:///c:/Users/Dipti/AndroidStudioProjects/livora-master/docs/FEATURES.md) | Functional breakdown of listing, search, chat, monetization, and notification modules |
| [docs/ENV_VARIABLES.md](file:///c:/Users/Dipti/AndroidStudioProjects/livora-master/docs/ENV_VARIABLES.md) | Detailed environment variables & configuration keys documentation |
