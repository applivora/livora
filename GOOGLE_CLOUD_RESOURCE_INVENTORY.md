# Google Cloud Resource Inventory — Livora

**Project:** `application-livora`  
**Date:** 2026-08-08  
**Legend:** USED | REQUIRED | POTENTIALLY UNUSED | UNUSED

---

## Cloud Scheduler jobs (code-defined)

| Resource | Status | Notes |
| -------- | ------ | ----- |
| `scheduledMaintenance` (new) | USED / REQUIRED | Every 6h: bundle + payment retry + expire listings |
| `cleanupOldChatPartitions` | USED / REQUIRED | Monthly chat archive/purge (fixed) |
| `generateHomepageBundle` (old schedule) | REMOVED from exports | Logic reused by maintenance + `generateBundleManual` |
| `retryFailedFulfillments` (old schedule) | REMOVED from exports | Logic reused by maintenance |
| `deleteExpiredListings` (old schedule) | REMOVED from exports | Logic in `listing_expiry.js` + maintenance |
| Console orphan jobs | POTENTIALLY UNUSED | Verify in Console before delete |

---

## Secret Manager

| Secret | Status | Notes |
| ------ | ------ | ----- |
| `RAZORPAY_KEY_SECRET` | USED / REQUIRED | Class A |
| `RAZORPAY_WEBHOOK_SECRET` | USED / REQUIRED | Class A |
| `RAZORPAY_KEY_ID` | USED (now `defineString`) | Public key id — not Secret Manager |
| Old secret versions | POTENTIALLY UNUSED | Destroy in Console after confirming enabled version |

---

## Cloud Storage / buckets

| Resource | Status | Notes |
| -------- | ------ | ----- |
| Default Firebase Storage bucket | USED / REQUIRED | `buddy_images/`, bundles, chat archives |
| `bundles/homepage_bundle.json` | USED / REQUIRED | Homepage cost optimization |
| `chat_archives/` | USED / REQUIRED | Chat retention archives |
| Orphan buckets | POTENTIALLY UNUSED | Console check only — do not auto-delete |

---

## Cloud Functions (exports)

| Function | Status |
| -------- | ------ |
| `sendChatNotification` | USED / REQUIRED |
| `checkRateLimit` / `getRateLimitStatus` | USED / REQUIRED |
| `reportContent` / `getReports` | USED / REQUIRED |
| `createPaymentOrder` / `verifyPaymentSignature` | USED / REQUIRED |
| `handleRazorpayWebhook` / `handleRazorpayWebhookV2` | USED / REQUIRED |
| `scheduledMaintenance` | USED / REQUIRED |
| `cleanupOldChatPartitions` | USED / REQUIRED |
| `generateBundleManual` | USED / REQUIRED (admin/manual) |
| `expireListingsManual` | USED / REQUIRED (ops/test) |
| `cleanupChatPartitionsManual` | USED / REQUIRED (ops/test) |

---

## Cloud Run / Artifact Registry / Cloud Build / Logging

| Resource | Status | Notes |
| -------- | ------ | ----- |
| Cloud Run (CF v2) | USED / REQUIRED | ₹0 in provided cumulative export |
| Artifact Registry | USED | ₹0 in export — monitor |
| Cloud Build | USED on deploy | ₹0 in export |
| Cloud Logging | USED | ₹0 in export |

---

## Firebase products (non-GCP SKU list)

| Product | Status |
| ------- | ------ |
| Auth | USED / REQUIRED |
| Firestore | USED / REQUIRED |
| RTDB | USED / REQUIRED |
| FCM | USED / REQUIRED |
| Hosting | UNUSED (not in firebase.json) |
| Analytics package | UNUSED in Dart |
| App Check package | UNUSED in Dart runtime |

---

## APIs / third-party

| Resource | Status |
| -------- | ------ |
| Razorpay | USED / REQUIRED |
| AdMob / Play Billing | USED |
| MapTiler / Google Maps | USED |
