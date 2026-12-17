# ADR 0003: Razorpay Native SDK & Asynchronous Webhook Fulfillment

- **Status**: Accepted
- **Date**: 2026-07-25
- **Deciders**: Core Engineering Team

---

## Context & Problem Statement
Integrating payment processing directly on mobile clients poses reliability and security risks:
1. Client network drops during checkout can result in a paid user not receiving their subscription.
2. Relying solely on client-side confirmation allows malicious users to attempt parameter manipulation.

---

## Decision Outcome
Chosen Option: **Native SDK Integration with Server-Side Asynchronous Webhook Fulfillment (`handleRazorpayWebhookV2`)**.

1. Mobile client launches native checkout modal via Razorpay SDK.
2. Web client launches JavaScript Checkout bridge.
3. Upon payment completion, Razorpay server sends an asynchronous HTTP POST webhook to `handleRazorpayWebhookV2`.
4. The Cloud Function verifies the `x-razorpay-signature` using HMAC-SHA256 and updates `/user_membership/{userId}` idempotently.

---

## Consequences
- **Positive**: Guaranteed subscription delivery regardless of client app state; strong cryptographic protection against fraud.
- **Tradeoffs**: Requires maintaining active webhook endpoints and secrets in Cloud Functions environment.
