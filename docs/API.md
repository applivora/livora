# Cloud Functions API Reference Guide - Livora

This document provides complete documentation for all backend API endpoints and Cloud Functions v2 in the Livora platform.

---

## 1. Overview & Authentication Standard

All callable functions utilize Firebase Functions v2 Callable Protocol (`onCall`).
- **Authentication**: Requirements are checked via `request.auth.uid`. Unauthenticated requests throw an `Authentication required` error.
- **Base Endpoint URL (Callable)**: Managed automatically by Firebase SDK via `FirebaseFunctions.instance.httpsCallable('functionName')`.
- **Base Endpoint URL (HTTP Webhooks)**: `https://us-central1-application-livora.cloudfunctions.net/<functionName>`

---

## 2. Callable Functions Catalog

### 2.1 `sendChatNotification`
- **Implementation**: [`functions/index.js`](file:///c:/Users/Dipti/AndroidStudioProjects/livora-master/functions/index.js#L39-L150)
- **Purpose**: Dispatches push notifications directly to a chat message recipient if they are offline or outside the target chat room.
- **Authentication**: Required (`request.auth.uid` must equal `senderId`).
- **Request Payload**:
  ```json
  {
    "receiverId": "string (required)",
    "senderId": "string (required)",
    "senderName": "string (required)",
    "message": "string (required)",
    "chatRoomId": "string (required)"
  }
  ```
- **Response Payload**:
  ```json
  {
    "success": true,
    "messageId": "projects/application-livora/messages/1722345678",
    "executionTime": 42
  }
  ```
  *(Or if recipient is online in chat room: `{ "success": true, "skipped": true, "reason": "User is in chat with sender" }`)*

---

### 2.2 `createPaymentOrder`
- **Implementation**: [`functions/payment_service.js`](file:///c:/Users/Dipti/AndroidStudioProjects/livora-master/functions/payment_service.js)
- **Purpose**: Initializes a Razorpay order server-side and returns the Razorpay Order ID.
- **Authentication**: Required (`request.auth.uid`).
- **Request Payload**:
  ```json
  {
    "planId": "string (required, e.g. 'premium_monthly')",
    "amount": "number (required in INR, e.g. 299)",
    "currency": "string (optional, default 'INR')"
  }
  ```
- **Response Payload**:
  ```json
  {
    "success": true,
    "orderId": "order_NzK89aBC123",
    "amount": 29900,
    "currency": "INR"
  }
  ```

---

### 2.3 `verifyPaymentSignature`
- **Implementation**: [`functions/payment_service.js`](file:///c:/Users/Dipti/AndroidStudioProjects/livora-master/functions/payment_service.js)
- **Purpose**: Client-side fallback signature verification for Razorpay payment success callbacks using HMAC-SHA256.
- **Authentication**: Required (`request.auth.uid`).
- **Request Payload**:
  ```json
  {
    "razorpayOrderId": "order_NzK89aBC123",
    "razorpayPaymentId": "pay_NzK99xYZ456",
    "razorpaySignature": "c2b64d..."
  }
  ```
- **Response Payload**:
  ```json
  {
    "success": true,
    "message": "Payment verified successfully"
  }
  ```

---

### 2.4 `checkRateLimit`
- **Implementation**: [`functions/rate_limiter.js`](file:///c:/Users/Dipti/AndroidStudioProjects/livora-master/functions/rate_limiter.js)
- **Purpose**: Evaluates client action velocity against rate limit rules.
- **Authentication**: Required (`request.auth.uid`).
- **Request Payload**:
  ```json
  {
    "action": "string (required: 'listings' | 'subscriptions' | 'messages')"
  }
  ```
- **Response Payload**:
  ```json
  {
    "allowed": true,
    "remaining": 4,
    "resetInSeconds": 3600
  }
  ```

---

### 2.5 `getRateLimitStatus`
- **Implementation**: [`functions/rate_limiter.js`](file:///c:/Users/Dipti/AndroidStudioProjects/livora-master/functions/rate_limiter.js)
- **Purpose**: Fetches remaining quota and current sliding window status for a user action.
- **Authentication**: Required (`request.auth.uid`).
- **Request Payload**:
  ```json
  {
    "action": "string (required: 'listings' | 'subscriptions' | 'messages')"
  }
  ```
- **Response Payload**:
  ```json
  {
    "action": "listings",
    "limit": 5,
    "count": 1,
    "remaining": 4
  }
  ```

---

### 2.6 `reportContent`
- **Implementation**: [`functions/report_handler.js`](file:///c:/Users/Dipti/AndroidStudioProjects/livora-master/functions/report_handler.js)
- **Purpose**: Submits a content abuse or fraud report against a listing, chat message, or user profile.
- **Authentication**: Required (`request.auth.uid`).
- **Request Payload**:
  ```json
  {
    "targetId": "string (required)",
    "targetType": "string (required: 'listing' | 'chat' | 'user')",
    "reason": "string (required)",
    "description": "string (optional)"
  }
  ```
- **Response Payload**:
  ```json
  {
    "success": true,
    "reportId": "rep_987654"
  }
  ```

---

### 2.7 `generateBundleManual`
- **Implementation**: [`functions/bundle_generator.js`](file:///c:/Users/Dipti/AndroidStudioProjects/livora-master/functions/bundle_generator.js)
- **Purpose**: Triggers manual regeneration of the homepage pre-aggregated listings bundle.
- **Authentication**: Required (`request.auth.uid` must be an admin user).
- **Request Payload**: `{}`
- **Response Payload**:
  ```json
  {
    "success": true,
    "itemsCount": 24,
    "generatedAt": "2026-07-30T21:00:00Z"
  }
  ```

---

## 3. HTTP Webhook Endpoints

### 3.1 `handleRazorpayWebhookV2`
- **Implementation**: [`functions/payment_service.js`](file:///c:/Users/Dipti/AndroidStudioProjects/livora-master/functions/payment_service.js)
- **Method**: `POST`
- **Headers Required**: `x-razorpay-signature: <HMAC_SHA256_HEX>`
- **Purpose**: Receives asynchronous webhook payment notifications from Razorpay server (`payment.captured`, `order.paid`). Validates signature, logs order in `/orders/{orderId}`, and unlocks user subscription in `/user_membership/{userId}`.
- **Response Code**: `200 OK` (or `400 Bad Request` if signature fails).
