# Firebase Cost Optimization — Livora

**Date:** 2026-08-08  
**Decision:** KEEP Firebase. Optimize Google Cloud ancillary costs. Fix listing expiry and chat cleanup.

---

## 1. Executive Summary

Historical cumulative GCP spend **Dec 2025 – Aug 8, 2026**: **₹139.23** (not monthly). Average ~**₹17/mo**.

| Service | Cumulative | Cause |
| ------- | ---------: | ----- |
| Cloud Scheduler | ₹109.25 | 4 `onSchedule` jobs (free tier = 3/billing account) |
| Secret Manager | ₹27.98 | Razorpay secrets + likely old versions |
| Cloud Storage | ₹2.00 | Media / bundles / archives |

**Optimization:** Reduce to **2** Scheduler jobs; move `RAZORPAY_KEY_ID` out of Secret Manager; fix broken expiry/chat cleanup. Expected future run-rate **₹0–₹5/mo**.

---

## 2. Current Architecture

Flutter app → Firebase Auth, Firestore, RTDB, Storage, FCM, Cloud Functions v2.  
Cloud Functions use Secret Manager (Razorpay) and Cloud Scheduler (cron).

---

## 3. Firebase Services Used

Auth, Firestore, RTDB, Storage, Cloud Functions, FCM. Analytics/App Check declared but unused in runtime Dart.

---

## 4. Google Cloud Services Used

Cloud Scheduler, Secret Manager, Cloud Storage (confirmed billed). Cloud Run / Artifact Registry / Logging at ₹0 in the provided export.

---

## 5. Cloud Scheduler Analysis

| Job (before) | Frequency | Required? | Action |
| ------------ | --------- | --------- | ------ |
| `generateHomepageBundle` | every 15 min | Yes | Merged into `scheduledMaintenance` |
| `retryFailedFulfillments` | every 15 min | Yes | Merged into `scheduledMaintenance` |
| `deleteExpiredListings` | daily | Yes | Fixed + merged into `scheduledMaintenance` |
| `cleanupOldChatPartitions` | monthly | Yes | Fixed; remains 2nd job |

**After:** `scheduledMaintenance` (every 6h IST) + `cleanupOldChatPartitions` (monthly IST) = **2 jobs**.

---

## 6. Secret Manager Analysis

| Secret | Class | Runtime? | Optimize |
| ------ | ----- | -------- | -------- |
| `RAZORPAY_KEY_ID` | B (public key id) | Yes | Moved to `defineString` |
| `RAZORPAY_KEY_SECRET` | A | Yes | KEEP in Secret Manager |
| `RAZORPAY_WEBHOOK_SECRET` | A | Yes | KEEP in Secret Manager |

Console: destroy old/disabled versions; stay ≤6 active versions account-wide.

---

## 7. Cloud Storage Analysis

Firebase default bucket for images (`buddy_images/`), homepage bundles, chat archives. ₹2 cumulative → **KEEP**. No bucket deletes.

---

## 8. Root Cause of Costs

1. Scheduler bills **per job**, not per execution → 4 jobs exceeded free tier.  
2. Secret Manager versions beyond free tier (and/or shared billing account).  
3. Storage negligible.

---

## 9. Unused Resources

- Console-only orphan Scheduler jobs: **POTENTIALLY UNUSED — verify before delete**  
- Stale Secret Manager versions: **POTENTIALLY UNUSED — destroy after confirming current version**  
- `firebase_analytics` / App Check packages: unused in Dart runtime

---

## 10. Recommended Optimizations (implemented in code)

1. Merge bundle + payment retry + listing expiry into `scheduledMaintenance` (6h).  
2. Fix listing expiry (expire at `now`, paginate, rethrow errors, set `expiryDate` on payment).  
3. Fix chat cleanup (reliable room listing, explicit bucket, serial processing, manual callable).  
4. `RAZORPAY_KEY_ID` → `defineString`.  
5. Bundle client cache TTL → 6 hours.

---

## 11. Security Considerations

Class A Razorpay secrets stay in Secret Manager. Never move secrets to the Flutter client. Manual callables require auth (+ admin for destructive cleanup where applicable).

---

## 12. Before/After Architecture

**Before:** 4 Scheduler jobs + 3 secrets.  
**After:** 2 Scheduler jobs + 2 secrets (+ KEY_ID as string param).

---

## 13. Cost Projection

| Service | Historical cumulative | Expected monthly after |
| ------- | --------------------: | ---------------------: |
| Cloud Scheduler | ₹109.25 | ₹0 (if ≤3 jobs free on account) |
| Secret Manager | ₹27.98 | ₹0–₹5 |
| Cloud Storage | ₹2.00 | ~₹0–₹1 |
| **Run-rate** | ~₹17/mo | **₹0–₹5/mo** |
| **Annual** | ~₹204 | **₹0–₹60** |

---

## 14. Testing Results

| Check | Result |
| ----- | ------ |
| `require('./index.js')` exports | **Pass** — `scheduledMaintenance`, `cleanupOldChatPartitions`, `expireListingsManual`, `cleanupChatPartitionsManual` present; old schedule exports gone |
| Flutter `bundle_service.dart` analyze | **Pass** — no issues; TTL = 6 hours |
| `functions` eslint | Pre-existing CRLF/indent noise across repo (not a deploy blocker) |
| Live expire/chat callables | Requires deploy + admin auth — run after deploy |
| Console job count | Confirm **2** scheduled functions after deploy; delete orphan jobs for removed exports |

### Deploy checklist (required for ₹0 Scheduler)

1. `firebase deploy --only functions`
2. Cloud Console → Cloud Scheduler: delete leftover jobs for `generateHomepageBundle`, `retryFailedFulfillments`, `deleteExpiredListings` if still present
3. Set `RAZORPAY_KEY_ID` as Functions env/param string (removed from Secret Manager binding)
4. Destroy unused SM versions; optionally delete obsolete `RAZORPAY_KEY_ID` secret object after param is set
5. Confirm composite index `listings: visibility + expiryDate` is Enabled

---

## 15. Rollback Plan

Redeploy previous git revision of `functions/` and `lib/services/bundle_service.dart`. Re-add old `onSchedule` exports if needed. Do not delete Secret Manager secrets during rollback.

---

## 16. Final Recommendation

**KEEP FIREBASE.**  
Cloud Scheduler: **OPTIMIZE** (4→2).  
Secret Manager: **KEEP + OPTIMIZE**.  
Cloud Storage: **KEEP**.  
Listing expiry / chat cleanup: **FIXED**.

> Expected future monthly cost: **₹0–₹5**  
> Expected future annual cost: **₹0–₹60**
