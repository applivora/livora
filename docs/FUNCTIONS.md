# Firebase Cloud Functions v2 Reference - Livora

This document describes all 14 Node.js Cloud Functions v2 running in the Livora backend environment ([`functions/index.js`](file:///c:/Users/Dipti/AndroidStudioProjects/livora-master/functions/index.js)).

---

## 1. Global Options & Runtime Configuration

- **Node.js Runtime**: Node.js 22 (2nd Generation Cloud Functions).
- **Concurrency & Limits**: Configured globally with `setGlobalOptions({ maxInstances: 10 })` to limit cold start memory footprint and prevent unexpected billing spikes.
- **In-Memory Caching (`function_cache.js`)**: Caches active user tokens and online status in node memory with a 5-minute TTL to reduce Firestore document reads.

---

## 2. Functions Breakdown

### 2.1 `sendChatNotification`
- **Module**: `index.js`
- **Trigger**: Callable HTTPS (`onCall`)
- **Max Instances**: `10`
- **Purpose**: Dispatches push notifications directly to offline message recipients.
- **Security**: Authenticated. `request.auth.uid` must equal `senderId`.
- **Flow**:
  1. Checks local node memory cache (`functionCache.getUser(receiverId)`).
  2. If missing, reads `/users/{receiverId}` from Firestore and caches it.
  3. Verifies if receiver is online and active in the same chat room (skips notification if active).
  4. Formats FCM payload with high priority channel `chat_notifications` and calls `admin.messaging().send()`.
- **Frontend Caller**: Called by `OptimizedChatService.sendMessage()` in Flutter.

---

### 2.2 `createPaymentOrder`
- **Module**: `payment_service.js`
- **Trigger**: Callable HTTPS (`onCall`)
- **Max Instances**: `5`
- **Purpose**: Communicates with Razorpay REST API to generate a server-validated `razorpayOrderId`.
- **Security**: Authenticated.
- **Frontend Caller**: Called by `PaymentService.createOrder()` prior to opening payment modal.

---

### 2.3 `verifyPaymentSignature`
- **Module**: `payment_service.js`
- **Trigger**: Callable HTTPS (`onCall`)
- **Max Instances**: `5`
- **Purpose**: Verifies Razorpay payment signature synchronously on client completion fallback using HMAC-SHA256 algorithm.
- **Security**: Authenticated.

---

### 2.4 `handleRazorpayWebhookV2`
- **Module**: `payment_service.js`
- **Trigger**: HTTP `onRequest` Webhook Endpoint
- **Url**: `https://us-central1-application-livora.cloudfunctions.net/handleRazorpayWebhookV2`
- **Purpose**: Asynchronous handler for Razorpay `payment.captured` webhooks. Validates `x-razorpay-signature` against secret, writes transaction record to `/orders/{orderId}`, and fulfills user membership in `/user_membership/{userId}`.
- **Idempotency**: Reads `/orders/{orderId}` before execution. If status is already `'fulfilled'`, returns `200 OK` immediately.

---

### 2.5 `deleteExpiredListings`
- **Module**: `index.js`
- **Trigger**: Scheduled Cron (`onSchedule`, Schedule: `"15 0 * * *"`, UTC timezone)
- **Purpose**: Queries `/listings` collection for visible listings where `expiryDate < NOW - 24 hours` and batch updates their status to `visibility: false, status: 'expired'`.

---

### 2.6 `cleanupOldChatPartitions`
- **Module**: `chat_cleanup.js`
- **Trigger**: Scheduled Cron (`onSchedule`, Schedule: `"0 2 1 * *"`, 2 AM UTC on 1st of every month)
- **Purpose**: Scans Realtime Database `/chat_rooms/{roomId}/messages/{partition}` and purges message partition nodes older than 90 days to maintain small RTDB tree sizes.

---

### 2.7 `generateHomepageBundle`
- **Module**: `bundle_generator.js`
- **Trigger**: Scheduled Cron (`onSchedule`, Schedule: `"0 */6 * * *"`, Every 6 hours)
- **Purpose**: Pre-fetches top active listings across all 4 categories, formats a compressed bundle payload, and writes to `/bundles/homepage_bundle` in Firestore.

---

### 2.8 `generateBundleManual`
- **Module**: `bundle_generator.js`
- **Trigger**: Callable HTTPS (`onCall`)
- **Purpose**: Allows admin users to manually force regeneration of the homepage listing bundle.

---

### 2.9 `checkRateLimit` & `getRateLimitStatus`
- **Module**: `rate_limiter.js`
- **Trigger**: Callable HTTPS (`onCall`)
- **Purpose**: Evaluates client action velocity against rate limit windows configured in `/rate_limits/{userId}`.

---

### 2.10 `reportContent` & `getReports`
- **Module**: `report_handler.js`
- **Trigger**: Callable HTTPS (`onCall`)
- **Purpose**: Accepts user content abuse reports, validates target existence, and writes to `/reports` collection for admin moderation review.
