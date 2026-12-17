# Migration Checklist — Livora

**Purpose:** Practical step-by-step checklist for cost reduction and (only if approved) migration.  
**Default recommendation:** Execute **Track A** only. Do **not** run Track B/C against production without explicit written approval.

Related docs:
- [`FIREBASE_MIGRATION_AND_COST_AUDIT.md`](./FIREBASE_MIGRATION_AND_COST_AUDIT.md)
- [`FIREBASE_SERVICE_INVENTORY.md`](./FIREBASE_SERVICE_INVENTORY.md)

---

## Safety rules (always)

- [ ] No deletion of Firebase projects, Auth users, Firestore data, RTDB data, or Storage buckets
- [ ] No production security-rule changes without staging verification
- [ ] No credential rotation unless separately approved
- [ ] No production env var changes without rollback plan
- [ ] No production data migration until dual-run verified
- [ ] Keep Razorpay webhook pointing at a known-good endpoint during any backend work

---

## Track A — Keep Firebase & reduce ~₹25 bill (RECOMMENDED)

### A0. Billing confirmation (read-only)

- [ ] Open Google Cloud Console → Billing → Reports
- [ ] Group by **SKU** for project `application-livora` (last 30–90 days)
- [ ] Export CSV of cost breakdown
- [ ] Confirm whether top lines are:
  - [ ] Artifact Registry storage
  - [ ] Cloud Build
  - [ ] Cloud Logging
  - [ ] Cloud Run
  - [ ] Cloud Storage
  - [ ] Firebase Auth (phone)
  - [ ] Firestore / RTDB
- [ ] Set budget alert at ₹50 and ₹100

### A1. Artifact Registry hygiene

- [ ] List Artifact Registry repos used by Cloud Functions
- [ ] Note total stored GB (free allowance = 500 MB)
- [ ] Delete old unused function images (keep last N successful)
- [ ] Enable cleanup / retention policy so future deploys do not accumulate forever
- [ ] Re-check bill next cycle

### A2. Cloud Logging

- [ ] Check log retention period
- [ ] Reduce retention to 7–14 days for non-audit logs (if acceptable)
- [ ] Avoid `debug` spam in production functions
- [ ] Confirm logger usage in `functions/` is not printing secrets

### A3. Reduce bundle cron cost (code change — staging first)

Current code in `functions/bundle_generator.js`:

```text
schedule: "*/15 * * * *"
```

- [ ] Deploy to **staging** / non-prod first if available
- [ ] Change schedule to `0 */6 * * *` (every 6 hours) — matches docs intent
- [ ] Verify homepage still loads listings (bundle or Firestore fallback in `bundle_service.dart`)
- [ ] Deploy to production only after verification
- [ ] Monitor Firestore read charts for drop

### A4. Deploy discipline

- [ ] Use Functions emulator for day-to-day backend work
- [ ] Avoid unnecessary `firebase deploy --only functions`
- [ ] Batch function changes into fewer deploys

### A5. Storage / media hygiene (future-proof)

- [ ] Confirm client compression in upload paths
- [ ] Add lifecycle rule for `chat_archives/` (e.g. delete after 365 days)
- [ ] Audit public objects under `bundles/`
- [ ] Confirm Storage security rules in Firebase Console (rules file missing from repo)

### A6. Dead / incomplete Firebase features

- [ ] Decide: implement Analytics events **or** remove `firebase_analytics` dependency
- [ ] Decide: activate App Check per `docs/APP_CHECK_SETUP.md` **or** remove unused `firebase_app_check`
- [ ] If activating App Check: start in **monitoring** mode before enforcement

### A7. Security quick wins (non-destructive)

- [ ] Verify `storage.rules` in Console; export into repo for version control
- [ ] Restrict access to `application-livora-default-rtdb-export.json` (treat as sensitive)
- [ ] Confirm Razorpay secrets are only in Functions env/Secret Manager (not committed)
- [ ] Confirm `.env` remains gitignored

### A8. Verify “bill reduced”

- [ ] Wait one full billing cycle
- [ ] Compare SKU costs to A0 baseline
- [ ] Document result in a short note (date, before ₹, after ₹)

---

## Track B — Hybrid (only if Storage egress becomes expensive)

**Trigger:** Billing shows Storage / download bandwidth as a major SKU (not Artifact Registry).

### B1. Decide media target

- [ ] Choose Cloudflare R2 **or** Cloudinary (project already has `cloudinary_public` declared)
- [ ] Create **staging** bucket/account

### B2. Upload path dual-write

- [ ] Update `FirebaseStorageService` (or add adapter) to upload to new store
- [ ] Keep writing Firebase URLs until cutover flag enabled
- [ ] Store both URLs during transition if needed

### B3. Backfill

- [ ] Inventory `buddy_images/` objects
- [ ] Copy to new store
- [ ] Script to rewrite `listings.media[]` and profile photo fields on **staging copy** first

### B4. Cutover

- [ ] Feature-flag clients to prefer new CDN URLs
- [ ] Keep Firebase bucket read-only for ≥ 30 days
- [ ] Monitor broken image rates

### B5. Do **not** move in hybrid (keep on Firebase)

- [ ] Auth
- [ ] Firestore
- [ ] RTDB chat
- [ ] Cloud Functions (except maybe bundle storage destination)
- [ ] FCM

---

## Track C — Full migration (NOT recommended at current cost)

Complete only after written approval of Track C.

### Phase 0 — Preconditions

- [ ] Track A completed and billed SKUs understood
- [ ] Written approval to migrate
- [ ] Staging environment funded
- [ ] Rollback owner assigned
- [ ] Feature-parity checklist from audit doc copied into issue tracker

### Phase 1 — Infrastructure

- [ ] Provision replacement Auth/DB/Realtime/Storage/Functions
- [ ] Provision SMS provider for phone OTP (Twilio/MSG91)
- [ ] Keep FCM project for push (recommended)
- [ ] Create staging Flutter flavors / dart-defines

### Phase 2 — Database

- [ ] Design Postgres (or other) schema for:
  - [ ] users
  - [ ] listings (+ typeData JSON)
  - [ ] payment_orders / transactions
  - [ ] reports / rate_limits
  - [ ] plan_prices / premium_plans
  - [ ] promo_banners / user_settings
- [ ] Map geohash / geo queries
- [ ] Build export from Firestore (staging export first)
- [ ] Build import + ID preservation (`uid` / doc ids)
- [ ] Port security rules → RLS
- [ ] Recreate indexes from `firestore.indexes.json`

### Phase 3 — Authentication

- [ ] Export Auth users (staging/test first)
- [ ] Import with **same UIDs**
- [ ] Configure Google OAuth on new IdP
- [ ] Configure Phone OTP SMS templates (India)
- [ ] Test login on physical devices
- [ ] Plan forced re-login vs silent token exchange

### Phase 4 — Storage

- [ ] Copy media + bundles + archives
- [ ] URL rewrite plan
- [ ] Signed URL / public ACL equivalent to current behavior
- [ ] Validate listing detail images

### Phase 5 — Backend

- [ ] Port `createPaymentOrder` / `verifyPaymentSignature`
- [ ] Port `handleRazorpayWebhookV2` (HMAC + idempotency)
- [ ] Port `sendChatNotification` (FCM)
- [ ] Port rate limit + reports
- [ ] Port `deleteExpiredListings`
- [ ] Port chat cleanup
- [ ] Port homepage bundle generator
- [ ] Point Razorpay **test** webhook to staging
- [ ] Only then schedule production webhook cutover window

### Phase 6 — Frontend

- [ ] Replace Firebase Auth calls
- [ ] Replace Firestore repositories (`optimized_data_service`, forms, details)
- [ ] Replace RTDB chat (`optimized_chat_service`)
- [ ] Replace Storage uploads
- [ ] Replace callable Functions clients
- [ ] Keep AdMob / IAP / Maps / MapTiler working
- [ ] Feature-flag old vs new backend

### Phase 7 — Testing

- [ ] Auth: phone + Google
- [ ] Listing CRUD + expiry job
- [ ] Payments test mode end-to-end
- [ ] Chat two-device realtime
- [ ] FCM background/killed
- [ ] Moderation admin path
- [ ] Rate limits
- [ ] Web + Android (+ iOS if shipping)
- [ ] Performance smoke (home, search, chat)
- [ ] Security regression (unauthorized writes denied)

### Phase 8 — Production cutover

- [ ] Maintenance communication
- [ ] Freeze writes briefly if required
- [ ] Final data sync
- [ ] Switch clients / webhook / DNS
- [ ] On-call monitoring 24–72h

### Phase 9 — Verification

- [ ] Auth success rate
- [ ] Payment fulfill rate / no duplicates
- [ ] Chat message delivery
- [ ] Push delivery
- [ ] Error/crash rates
- [ ] Cost dashboards on new vendors

### Phase 10 — Firebase shutdown (optional, late)

- [ ] ≥ 30-day rollback window elapsed
- [ ] Cold backups verified
- [ ] Disable billing alerts noise
- [ ] **Do not delete** until explicitly approved again
- [ ] Document final decommission date

---

## Feature-parity sign-off (required before any production cutover)

Copy and tick during Track C Phase 7–9:

- [ ] Phone OTP login
- [ ] Google Sign-In
- [ ] Profiles + photo
- [ ] All 4 listing types publish/edit/hide
- [ ] Free/rewarded listing rules
- [ ] Premium / Razorpay / IAP paths
- [ ] Ads behavior (mobile)
- [ ] Chat + FCM
- [ ] Maps / autocomplete
- [ ] Admin moderation
- [ ] Rate limits
- [ ] Scheduled expiry + cleanup
- [ ] Homepage bundle or equivalent performance

**Sign-off:**

| Role | Name | Date | Approved? |
| ---- | ---- | ---- | --------- |
| Engineering | | | [ ] |
| Product | | | [ ] |
| (Optional) Finance | | | [ ] |

---

## Immediate next actions (this week)

**Confirmed:** ₹139.23 is **cumulative** Dec 2025–Aug 8, 2026 (~**₹17/mo**). Dominated by Cloud Scheduler (₹109) + Secret Manager (₹28) + Storage (₹2).

1. [ ] Export Billing **by month** for Scheduler / Secret Manager / Storage → fill table in audit §5.1
2. [ ] Cloud Console → Cloud Scheduler: list **all** jobs; delete orphans; aim for **≤3 jobs** on the billing account (free tier)
3. [ ] Secret Manager: destroy old versions of `RAZORPAY_*` secrets; confirm ≤6 active versions account-wide
4. [ ] Set budget alert at ₹50
5. [ ] Optional hygiene: slow `*/15` crons (does **not** cut Scheduler ₹; helps free-tier headroom)
6. [ ] **Do not** start Track C / full migration for cost reasons

---

*End of checklist*
