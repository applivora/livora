# Security Architecture & Abuse Prevention - Livora

This document details the security architecture, authentication mechanisms, database access rules, API protection layers, and abuse prevention workflows implemented across the Livora ecosystem.

---

## 1. Authentication Architecture

Livora relies on **Firebase Authentication** for identity management.

```mermaid
graph TD
    Client[Flutter Client App]
    PhoneAuth[Phone OTP Verification]
    GoogleAuth[Google Sign-In OAuth 2.0]
    FirebaseToken[Firebase Auth ID Token]
    Backend[Cloud Functions v2 & Firestore Rules]

    Client -->|User Phone Number| PhoneAuth
    Client -->|Google Account| GoogleAuth
    PhoneAuth --> FirebaseToken
    GoogleAuth --> FirebaseToken
    FirebaseToken -->|Bearer Token in Request| Backend
```

- **Supported Auth Providers**:
  1. **Phone Number OTP**: Primary authentication path for student and local landlord identity verification (`lib/screens/auth/phone_verification.dart`).
  2. **Google Sign-In**: OAuth 2.0 flow for instant account creation (`google_sign_in` package).
- **Session Tokens**: Client maintains short-lived Firebase Auth JWTs. Cloud Functions automatically extract and verify claims in `request.auth`.

---

## 2. Firebase App Check Protection

To prevent unauthorized API access, automated scrapers, and bot abuse:
- **Client Configuration**: Initialized in `lib/main.dart` via `AppCheckSetup`. Uses SafetyNet / Play Integrity on Android, DeviceCheck / App Attest on iOS, and reCAPTCHA v3 on Web.
- **Backend Enforcement**: Firebase Cloud Functions and Firestore enforce valid App Check attestation tokens before executing state-changing operations.

---

## 3. Database Security Rules

### 3.1 Cloud Firestore Protection (`firestore.rules`)
- **Principle of Least Privilege**: Users can only modify documents where `request.auth.uid == resource.data.userId`.
- **Public Reads**: Marketplace listings (`/listings`) are readable by anyone provided `visibility == true`.
- **Admin Elevation**: Privileged operations (modifying `/plan_prices` or banner configurations) require `isAdmin()` evaluated via `/users/$(request.auth.uid).accountStatus == 'admin'`.
- **Input Validation**: Listing titles (`3..100` chars), descriptions (`10..2000` chars), and numeric price fields are enforced at rule level.

### 3.2 Realtime Database Protection (`database.rules.json`)
- **Participant Isolation**: Access to `/chat_rooms/$roomId` requires the caller's UID to be part of the room ID (`uidA_uidB`) or listed in the room's participants. `/user_chats/$uid` is readable only by that user.
- **Message Content Limits**: Message strings are validated to `.length <= 5000` characters.
- **Partition Regex**: Partition keys under messages must match monthly format `^\d{4}_\d{2}$`.

---

## 4. Razorpay Webhook Security & Signature Verification

Razorpay payment webhook notifications arriving at `handleRazorpayWebhookV2` are secured using **HMAC-SHA256**:

```javascript
const crypto = require("crypto");
const expectedSignature = crypto
  .createHmac("sha256", process.env.RAZORPAY_WEBHOOK_SECRET)
  .update(rawRequestBody)
  .digest("hex");

if (expectedSignature !== req.headers["x-razorpay-signature"]) {
  logger.error("Invalid Razorpay webhook signature");
  return res.status(400).send("Invalid signature");
}
```

This prevents signature spoofing, man-in-the-middle replay attacks, and unauthorized subscription grants.

---

## 5. Server-Side Rate Limiting

Rate limiting is enforced via `checkRateLimit` Cloud Function using a sliding window stored in Firestore `/rate_limits/{userId}`:

| Action | Window Size | Max Allowed Requests |
| :--- | :--- | :--- |
| `listings` | 1 Hour | 5 Listing publications |
| `subscriptions` | 1 Hour | 10 Order creation attempts |
| `messages` | 1 Minute | 30 Outgoing messages |

Excessive velocity results in an `Error: Rate limit exceeded` rejection, preventing spam and database denial of service.

---

## 6. Abuse Prevention & Content Moderation

- **User Content Reporting**: Users can report suspicious listings, inappropriate messages, or scam accounts via `reportContent` callable function.
- **Moderation Workflow**: Reports are stored in `/reports/{reportId}` containing reporter ID, target ID, reason, and status (`'pending'`, `'reviewed'`, `'actioned'`). Admins access pending reports via `getReports`.
