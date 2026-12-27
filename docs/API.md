# Server API

The app calls one function, `api`, with `callServer(name, data)`. Everything needs a signed-in user. Errors use the standard Firebase codes.

| Action | Data | Returns |
| :--- | :--- | :--- |
| `startChat` | `otherUserId` | `isNew`, `remaining` free chats this month (null when unlimited) |
| `sendChatNotification` | `receiverId` | `success`. The text comes from the saved chat |
| `createPaymentOrder` | `planId`, `type`, `listingId` (not for subscriptions) | `orderDocId`, `orderId`, `amount` in paise, `currency`, `keyId`. The server sets the price |
| `verifyPaymentSignature` | `orderId`, `paymentId`, `signature` | `success`, `status`. The server checks the payment with Razorpay |
| `getFreeListingStatus` | none | `available`, `needsPhone`, `days` |
| `claimFreeListing` | `listingId` | `active`, `expiresAt` |
| `checkRateLimit` | `action`: `listings`, `subscriptions` or `messages` | `allowed`, `remaining`, `resetAt`, `limit` |
| `reportContent` | `itemType`, `itemId`, `reason`, `description` | `success`, `message`, `reportId` |
| `deleteAccount` | `confirm`: `DELETE` | `deleted` |
| `requestEmailOtp`, `verifyEmailOtp` | `email`; `code` | `verified`. Unavailable until `BREVO_API_KEY` is set |

Admins only:

| Action | Data |
| :--- | :--- |
| `getReports` | `status`, `limit` |
| `moderateListing` | `listingId`, `action`: `hide` or `restore`, `reason` |
| `setUserSuspended` | `userId`, `suspended`, `reason` |

## Razorpay webhook

`handleRazorpayWebhookV2` accepts `POST` with `x-razorpay-signature`. It handles `payment.captured`, `order.paid`, `payment.failed`, `refund.processed` and `payment.dispute.created`, `.won` and `.lost`. A bad signature gets 401; a failure gets 500, so Razorpay sends it again.
