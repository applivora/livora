# Firebase Migration & Cost Audit — Livora

**Project:** Livora (`application-livora`)  
**Stack:** Flutter (Android / iOS / Web) + Firebase Cloud Functions v2 (Node.js 22)  
**Audit date:** 2026-08-08  
**Mode:** Read-only analysis — **no production resources were modified**

---

## 1. Executive Summary

Livora is a co-living / rental marketplace deeply integrated with Firebase: Auth (Phone OTP + Google), Firestore (listings/users/payments), Realtime Database (partitioned chat), Cloud Storage (images + bundles + chat archives), Cloud Functions v2 (payments, FCM, cron), and FCM.

### Confirmed billing (owner-provided) — NOT a monthly bill

| Google Cloud Service | Cumulative cost (Dec 2025 – Aug 8, 2026) |
| -------------------- | --------------------------------------: |
| Cloud Scheduler | ₹109.25 |
| Secret Manager | ₹27.98 |
| Cloud Storage | ₹2.00 |
| **Total** | **₹139.23** |

**Do not treat ₹139.23 as a monthly charge.** Over ~8.3 months that is about **₹17/month** average.

> **Current estimated monthly run-rate: ₹17**  
> **Projected annual cost if unchanged: ₹200–₹220**

**Migration is not financially justified.** Full migration (e.g. Supabase Pro ≈ **$25/mo ≈ ₹2,100+**) would increase annual infra cost by roughly **10×** while adding large engineering risk.

**Verdict:** **KEEP FIREBASE** (optional light OPTIMIZE to approach ₹0 on Scheduler/Secrets).

---

## 2. Current Architecture

```text
┌─────────────────────────────────────────────────────────────┐
│ Flutter clients (Android, iOS, Web)                          │
│  Auth · Firestore · RTDB · Storage · FCM · Functions · Ads   │
└───────────────┬───────────────────────┬─────────────────────┘
                │                       │
     ┌──────────▼──────────┐   ┌────────▼─────────┐
     │ Firebase Auth       │   │ MapTiler / Maps  │
     │ Phone OTP + Google  │   │ AdMob / IAP      │
     └──────────┬──────────┘   └──────────────────┘
                │
     ┌──────────▼──────────────────────────────────────────┐
     │ Firestore: users, listings, payment_orders,          │
     │ reports, rate_limits, plan_prices, promo_banners…    │
     └──────────┬──────────────────────────────────────────┘
                │
     ┌──────────▼──────────┐     ┌─────────────────────────┐
     │ RTDB chat partitions│◄────│ Cloud Functions v2      │
     │ + presence/FCM meta │     │ payments, FCM, cron,    │
     └─────────────────────┘     │ rate limit, reports,    │
                                 │ bundles, chat cleanup   │
                                 └───────────┬─────────────┘
                                             │
                    ┌────────────────────────┼────────────────┐
                    ▼                        ▼                ▼
              FCM push                 GCS / Storage     Razorpay API
                                       images+bundles    webhooks
```

**Platforms:** Flutter app package `buddy` / brand Livora; Android package `com.livora.app`.  
**Backend:** 14 Cloud Functions exports (callable + HTTP + scheduled).  
**No Firebase Hosting block** in `firebase.json`. **No CI/CD workflows** found in-repo.

---

## 3. Complete Firebase Usage

See companion file [`FIREBASE_SERVICE_INVENTORY.md`](./FIREBASE_SERVICE_INVENTORY.md) for file-level detail.

| Service | Used? | Role in Livora |
| ------- | ----- | -------------- |
| Auth | Yes | Phone OTP + Google Sign-In |
| Firestore | Yes | Core marketplace + payments + config |
| Realtime Database | Yes | Chat + presence |
| Cloud Storage | Yes | Media, homepage bundles, chat archives |
| Cloud Functions v2 | Yes | Payments, FCM, cron, moderation, rate limits |
| FCM | Yes | Chat push notifications |
| Analytics | Declared only | In `pubspec.yaml`; **no Dart usage found** |
| App Check | Declared only | Docs exist; **not activated in `main.dart`** |
| Hosting | No | Not configured |
| Remote Config | No | — |
| Crashlytics | No | — |
| Extensions | No | — |

---

## 4. Complete Google Cloud Usage

Confirmed billable SKUs (Dec 2025 – Aug 8, 2026): **Cloud Scheduler**, **Secret Manager**, **Cloud Storage** only (per owner export). Other Blaze-adjacent products (Cloud Run, Artifact Registry, Cloud Build, Logging) show **₹0** in that cumulative total.

| GCP product | Why Livora uses it | In ₹139.23 total? |
| ----------- | ------------------ | ----------------- |
| **Cloud Scheduler** | 4 `onSchedule` Cloud Functions | **Yes — ₹109.25 (78%)** |
| **Secret Manager** | 3 Razorpay `defineSecret`s | **Yes — ₹27.98 (20%)** |
| **Cloud Storage** | Media, bundles, chat archives | **Yes — ₹2.00 (1%)** |
| Cloud Run / Functions compute | Function execution | ₹0 in provided total (within free tier) |
| Artifact Registry / Cloud Build / Logging | Deploy pipeline | ₹0 in provided total |
| Firestore / RTDB / Auth (Firebase) | Core app | ₹0 in provided GCP SKU total |

**Not found in repo:** Static IPs, VPC connectors, BigQuery pipelines, Cloud Armor, dedicated Load Balancers.

---

## 5. Current Cost Analysis (corrected)

### 5.0 Critical correction

| Wrong interpretation | Correct interpretation |
| -------------------- | ---------------------- |
| “₹139/month” | **₹139.23 cumulative** from Dec 2025 through Aug 8, 2026 |
| “Firebase is expensive” | **~₹17/month** average ancillary GCP cost |
| “Must migrate to save money” | Migration floor (**~₹2,100+/mo**) **increases** cost |

Period length used for averages: **Dec 1, 2025 → Aug 8, 2026 ≈ 8.26 months**  
(8 full months + 8/31 of August).

| Metric | Value |
| ------ | ----: |
| Cumulative spend | **₹139.23** |
| Average monthly cost | **₹16.85** (≈ ₹17) |
| Scheduler share of total | 78.5% |
| Secret Manager share | 20.1% |
| Storage share | 1.4% |

### 5.1 Month-by-month table — status of data

**This environment cannot access Google Cloud Billing** (`gcloud` is not installed / not authenticated). Exact per-month cells **must** be filled from Billing Console. Until then, cells are marked **TBD**.

| Month | Cloud Scheduler | Secret Manager | Cloud Storage | Other Google Cloud | Total |
| ----- | --------------: | -------------: | ------------: | -----------------: | ----: |
| Dec 2025 | TBD | TBD | TBD | TBD | TBD |
| Jan 2026 | TBD | TBD | TBD | TBD | TBD |
| Feb 2026 | TBD | TBD | TBD | TBD | TBD |
| Mar 2026 | TBD | TBD | TBD | TBD | TBD |
| Apr 2026 | TBD | TBD | TBD | TBD | TBD |
| May 2026 | TBD | TBD | TBD | TBD | TBD |
| Jun 2026 | TBD | TBD | TBD | TBD | TBD |
| Jul 2026 | TBD | TBD | TBD | TBD | TBD |
| Aug 2026 (1–8) | TBD | TBD | TBD | TBD | TBD |
| **Total (confirmed)** | **₹109.25** | **₹27.98** | **₹2.00** | **₹0.00*** | **₹139.23** |

\*“Other” is ₹0 in the owner-provided SKU list; still verify month filters for Artifact Registry / Logging / Auth SMS.

#### How to fill the table (5 minutes in Console)

1. Google Cloud Console → **Billing** → linked account for `application-livora`
2. **Reports** → Group by **Service** → Filter services: Cloud Scheduler, Secret Manager, Cloud Storage
3. Group by **Time** = **Month** → date range Dec 1, 2025 – Aug 8, 2026
4. Optionally export CSV and paste amounts into the table above
5. Repeat once with Group by **SKU** to see “Job”, “Active secret versions”, “Storage”

### 5.2 What is actually costing money (from code + pricing)

#### A. Cloud Scheduler — ₹109.25 cumulative (~₹13.2/mo average)

Official pricing: **$0.10 per job per month**, **3 jobs free per billing account** (not per project). Billing is for **job existence**, not execution count.

Livora code defines **4** scheduled functions:

| Job (function) | Schedule | File |
| -------------- | -------- | ---- |
| `generateHomepageBundle` | `*/15 * * * *` (every 15 min) | `bundle_generator.js` |
| `retryFailedFulfillments` | `*/15 * * * *` (every 15 min) | `payment_service.js` |
| `deleteExpiredListings` | `15 0 * * *` (daily) | `index.js` |
| `cleanupOldChatPartitions` | `0 3 1 * *` (monthly) | `chat_cleanup.js` |

**Implication:** With 4 jobs and 3 free, **at least 1 job is paid** (~$0.10/mo ≈ ₹8–10) if the free tier is fully available to this billing account. Average ~₹13/mo implies ~1–2 paid jobs (free tier partly consumed by other projects on the same billing account, orphaned legacy Scheduler jobs, and/or FX).

**Important:** Changing cron from every 15 minutes → every 6 hours does **not** reduce Cloud Scheduler charges (same job count). It only reduces Function invocations / Firestore reads / Storage overwrites (still within free tier at current scale per the ₹0 Functions line).

#### B. Secret Manager — ₹27.98 cumulative (~₹3.4/mo average)

Code binds three secrets via `defineSecret` in `payment_service.js`:

- `RAZORPAY_KEY_ID`
- `RAZORPAY_KEY_SECRET`
- `RAZORPAY_WEBHOOK_SECRET`

Official pricing: **6 active secret versions free** / billing account; then **~$0.06 per active version per location per month**; access ops mostly free under 10k/mo.

**Why any charge with only 3 secrets?** Common causes:

1. **Old secret versions** left Enabled/Disabled (not Destroyed) after rotations/redeploys  
2. Free tier of 6 versions shared across **other projects** on the same billing account  
3. Extra secrets created in Console beyond these three  

These secrets are **required** for Razorpay — not unused — but version hygiene can cut the bill.

#### C. Cloud Storage — ₹2.00 cumulative (~₹0.24/mo)

Used for listing/profile images (`buddy_images/`), homepage bundles, chat archives. Effectively **near free**. Not a migration driver.

### 5.3 Recurring? Increasing? Still charging?

| Question | Best answer from available evidence |
| -------- | ----------------------------------- |
| Which months charged? | **Unknown until monthly Billing export** (table TBD) |
| Recurring every month? | **Yes, expected** — Scheduler jobs and active secret versions bill continuously while they exist |
| Increasing? | **Cannot confirm trend** without monthly series; resource count is stable in code (4 jobs, 3 secrets) → expect **flat** ~₹15–20/mo, not exponential growth |
| Still generating charges now? | **Yes**, if the 4 Scheduler jobs and Razorpay secrets remain deployed |
| Any unused? | Scheduler jobs are all purposeful; secrets are required. Possible **orphan Scheduler jobs** or **stale secret versions** in Console |
| Can cost go to ₹0? | **Possibly for Scheduler + Secrets** if ≤3 Scheduler jobs on the billing account **and** ≤6 active secret versions account-wide. Storage likely stays ~₹0–few rupees |
| Meaningful savings from leaving Firebase? | **No** — see §10 / §23 |

### 5.4 Current run-rate (calculated)

| Metric | Estimate | Notes |
| ------ | -------: | ----- |
| Average monthly (cumulative ÷ 8.26) | **₹16.85** | Best single summary of historical burn |
| Most recent month's cost | **TBD** | Needs Jul/Aug Billing rows |
| Current monthly run-rate | **₹17** | Use average until latest month known |
| Highest monthly cost | **TBD** | Needs monthly series |
| Lowest monthly cost | **TBD** | Needs monthly series; Aug partial will look lower |
| Trend | **Assumed flat** | Stable job/secret inventory in repo |
| Projected next 12 months (unchanged) | **₹200–₹220** | 12 × ₹17 |

> **Current estimated monthly run-rate: ₹17**
>
> **Projected annual cost if unchanged: ₹204** (12 × ₹17; use ₹200–₹220 band)

### 5.5 Operational note (still worth doing, not for Scheduler ₹)

`generateHomepageBundle` and `retryFailedFulfillments` both run every 15 minutes. Reducing frequency lowers Function/Firestore/Storage churn (good hygiene) but **will not materially change the ₹109 Scheduler line**, which is priced per **job**, not per execution.

### 5.6 Prior internal cost model

`docs/livora_cost_analysis.md` projects hundreds–thousands ₹/mo at scale. Those are **future** models, not this ₹17 run-rate.

---

## 6. Unnecessary / Optimizable Costs (stay on Firebase)

| Optimization | Targets | Expected savings | Effort |
| ------------ | ------- | ---------------- | ------ |
| Reduce Scheduler jobs to ≤3 on the **billing account** (merge crons, delete orphans) | Cloud Scheduler ₹109 | Toward **₹0/mo** Scheduler if free tier covers remaining jobs | Low–Medium |
| Destroy old Secret Manager versions; confirm only 3 secrets | Secret Manager ₹28 | Toward **₹0/mo** if ≤6 active versions account-wide | Low |
| Keep Storage lifecycle on archives; compression | Cloud Storage ₹2 | Keep near ₹0 | Low |
| Slow `*/15` crons → hourly/6-hourly | Function free-tier headroom | **₹0** on current bill (already free) but prevents future burn | Low |
| Budget alert ₹50 | Surprise bills | Risk control | Low |

**Path to ~₹0/mo GCP ancillary cost:** stay on Firebase; fix Scheduler job count + secret version count. **No migration required.**

---

## 7. Firebase Services Currently Required

| Service | Required for feature parity? | Why |
| ------- | ---------------------------- | --- |
| Auth (Phone + Google) | **Yes** | Identity for students/landlords; rules + payments |
| Firestore | **Yes** | Entire domain model |
| RTDB | **Yes** | Real-time chat architecture |
| Storage | **Yes** | Media + bundles + archives |
| Cloud Functions | **Yes** | Razorpay secrecy, webhooks, FCM, cron |
| FCM | **Yes** | Chat notifications offline |
| Analytics | No (currently unused) | Optional |
| App Check | Recommended, not active | Abuse protection |
| Hosting | No | Not used |

---

## 8. Service Replacement Matrix

Only alternatives that can cover **this** project’s actual features:

| Current | Alternative 1 | Alternative 2 | Alternative 3 | Recommended if migrating |
| ------- | ------------- | ------------- | ------------- | ------------------------ |
| Firebase Auth (Phone + Google) | Supabase Auth + Twilio SMS | Appwrite Auth + SMS provider | Auth0 + Twilio | Supabase Auth **only if** accepting Twilio cost; Phone is expensive vs Firebase India OTP |
| Firestore | Supabase Postgres | Neon + custom API | Appwrite DB | Supabase Postgres (relational + RLS) |
| RTDB chat | Supabase Realtime | Ably / Pusher | Redis + WebSockets on Workers | Supabase Realtime **or keep RTDB** |
| Firebase Storage | Cloudflare R2 | Supabase Storage | Backblaze B2 | **R2** for egress-heavy media |
| Cloud Functions | Supabase Edge Functions | Cloudflare Workers | AWS Lambda | Supabase Edge + separate webhook worker (Node for Razorpay) |
| FCM | **Keep FCM** | OneSignal | | **Keep FCM** (Flutter + Android native path already built) |
| Firebase Hosting | N/A (unused) | Cloudflare Pages | Vercel | Only if publishing Flutter web |
| Cloud Scheduler | GitHub Actions cron | Cloudflare Cron | Supabase cron / pg_cron | Match chosen backend |
| App Check | Cloudflare Turnstile / custom attestation | reCAPTCHA | | Add when abuse appears |
| Maps | Keep Google Maps + MapTiler | MapLibre + MapTiler only | | Keep current hybrid |

---

## 9. Alternative Architecture Options

### Option A — Keep Firebase (unchanged)

Annual infra ≈ **₹204** at current run-rate. Engineering effort: **none**.

### Option A2 — Optimize Firebase + GCP (recommended next step)

Cut Scheduler jobs to ≤3 (billing-account free tier) + destroy stale secret versions.  
Projected annual: **₹0–₹50**. Engineering effort: **hours–1 day**.

### Option B — Hybrid

Only if Storage egress becomes material (today: **₹2 total** since Dec).  
Projected annual now: **still ~₹200** + new vendor floor. Effort: **weeks**. Savings vs keep: **~₹0 today**.

### Option C — Full migration

Supabase-class stack. Projected annual: **≥ ₹25,000** (+ SMS). Effort: **2–4+ months**. **Increases** cost ~**100×**.

---

## 10. Cost Comparison (actual projected savings)

Assumptions: owner-confirmed cumulative **₹139.23 / ~8.26 months** → **₹17/mo** run-rate; USD→INR ≈ ₹84–95; Supabase Pro from **$25/mo**.

| Option | Projected monthly | Projected annual | Engineering effort | Risk | Financially justified? |
| ------ | ----------------: | ---------------: | ------------------ | ---- | ---------------------- |
| **Keep Firebase** | **₹17** | **₹204** | None | Low | Baseline |
| **Optimize Firebase + GCP** | **₹0–₹5** | **₹0–₹60** | Hours–1 day | Low | **Yes** — saves up to ~₹200/yr |
| **Hybrid** | ~₹17+ now | ~₹204+ | Weeks | Medium | **No** at ₹2 lifetime Storage |
| **Full migration** | **≥ ₹2,100** | **≥ ₹25,000** | 2–4+ months | High | **No** — costs ~**100× more** |

### Keep vs migrate (savings math)

| | Annual cost |
| - | ----------: |
| Keep Firebase (current) | **₹204** |
| Optimize in place (best case ₹0) | **₹0** |
| Max savings from optimize | **~₹204/year** |
| Full migration | **≥ ₹25,000** |
| “Savings” from migration | **−₹24,800** (loss) |

**At ~₹17/month, migration is not a cost optimization — it is a cost increase plus reliability risk.**

---

## 11. Recommended Architecture

### Verdict mapping (service-by-service)

```text
Firebase Auth          → KEEP
Firestore              → KEEP
Realtime Database      → KEEP
Firebase Storage       → KEEP (₹2 cumulative — irrelevant)
Cloud Functions v2     → KEEP; optionally merge schedules to ≤3 Scheduler jobs
Secret Manager         → KEEP secrets; DESTROY old versions
Cloud Scheduler        → KEEP needed jobs; delete orphans; stay ≤3 paid-free
FCM                    → KEEP
Firebase Analytics     → REMOVE or implement intentionally
App Check              → IMPLEMENT (recommended) or remove dead dependency
```

### Why KEEP (cost evidence)

1. Confirmed burn is **~₹17/mo**, dominated by **Scheduler + Secrets**, not Firestore/Auth product fees.
2. Those two SKUs can be driven toward **₹0** with Console hygiene — without leaving Firebase.
3. Full migration annual floor (**~₹25k+**) dwarfs lifetime GCP spend so far (**₹139**).
4. Phone OTP + RTDB chat + Razorpay webhooks remain high-risk to rewrite.

---

## 12. Data Migration Plan

*(Only if Option C is ever approved. Do not run against production without explicit approval.)*

### Firestore → Postgres (example)

| Topic | Plan |
| ----- | ---- |
| What exists | `users`, `listings`, `payment_orders`, `transactions`, `reports`, `rate_limits`, `plan_prices`, banners, settings, legacy collections |
| Current schema | Document/NoSQL with nested maps (`typeData`, `position.geohash`) |
| New schema | Relational tables + JSONB for `typeData`; PostGIS or geohash columns for geo |
| Transformations | Timestamps → timestamptz; GeoPoint → geography; denormalized arrays → join tables if needed |
| Export | `gcloud firestore export` to GCS |
| Import | Custom ETL (Node/Python) into Postgres |
| ID preservation | Map Firebase `uid` / doc IDs as primary keys (text) |
| Indexes | Recreate composite indexes from `firestore.indexes.json` as SQL indexes |
| Rules → RLS | Translate `firestore.rules` to Postgres RLS policies |
| Backup / rollback | Keep Firestore online read-only during dual-write; cutover with feature flags |

**Destructive warning:** Dropping Firestore after cutover without a verified cold backup is irreversible data loss risk.

### RTDB chat → Realtime/Postgres

| Topic | Plan |
| ----- | ---- |
| Data | `/chat_rooms/.../messages/{YYYY_MM}` partitions |
| Export | REST shallow crawl + per-partition export (cleanup already knows this pattern) |
| New model | `messages(room_id, id, sender_id, content, created_at)` + Realtime channel per room |
| Retention | Preserve 30–90 day policy; archives already in GCS |

---

## 13. Authentication Migration Plan

| Step | Detail |
| ---- | ------ |
| Inventory users | Export Auth users via Admin SDK / Identity Toolkit |
| Providers | Phone + Google must both map |
| Password users | N/A (phone/Google oriented) |
| UID preservation | Critical — all Firestore `userId` / RTDB participants use Auth UIDs |
| Phone OTP | Provision Twilio/MSG91; test India delivery rates |
| Google OAuth | Reconfigure OAuth clients for new IdP |
| Session cutover | Dual-auth period or forced re-login (UX hit) |
| Risk | **🔴 High** — account lockouts, duplicate accounts, orphaned listings |

**Recommendation:** Do not migrate Auth while bill is ₹25/mo.

---

## 14. Storage Migration Plan

| Step | Detail |
| ---- | ------ |
| Inventory | List GCS prefixes: `buddy_images/`, `bundles/`, `chat_archives/` |
| URL rewrite | All listing `media[]` and profile `photoUrl` store absolute Firebase URLs |
| Copy | `gsutil -m rsync` or R2 migrator |
| Dual-read | Client accepts old + new hostnames during transition |
| CDN | R2 + Cloudflare CDN if hybrid |
| Rules | Replace missing `storage.rules` with equivalent IAM/RLS signed URLs |
| Rollback | Keep Firebase bucket read-only for 30 days |

---

## 15. Backend Migration Plan

| Function | Replacement concern |
| -------- | ------------------- |
| Razorpay webhook HTTP | Needs stable public HTTPS + raw body HMAC |
| Callable functions | Need JWT verification equivalent to Firebase Auth |
| Schedulers | Cron elsewhere |
| FCM send | Keep Admin SDK or HTTP v1 with Google credentials |
| Admin Firestore/RTDB | New DB drivers |

Payment fulfillment is **idempotent** today (`payment_orders` status). Any rewrite must preserve that.

---

## 16. Security Analysis

### Findings (read-only)

| Area | Finding | Severity |
| ---- | ------- | -------- |
| Firestore rules | Present; owner/admin helpers; public read for visible listings | Good baseline |
| RTDB rules | Participant isolation + message size + partition regex | Good |
| Storage rules | **Not in repository** | Medium — confirm console rules match intent |
| App Check | Documented but **not activated** | Medium — scrapers can hit public listing reads |
| Callable auth | Chat notify checks `request.auth.uid == senderId` | Good |
| Webhook HMAC | Razorpay signature verification implemented | Good |
| CORS | `cors.json` allows GET `*` | Acceptable for public media; review if PUTs allowed in console |
| Client configs | `google-services.json` / `firebase_options.dart` in repo | Expected for Firebase apps |
| RTDB export JSON in repo | Potential PII/chat dump | **High** if real production data — treat as secret data, restrict access |
| ENV docs | Example secrets in docs | Ensure examples are fake; rotate if real |

### Migration security risks

- Weak RLS during Postgres cutover
- Public Storage buckets during copy
- Webhook URL leak without signature verify
- Losing Admin-only paths for moderation
- Phone number enumeration on new SMS provider

---

## 17. Dependency Graph

```text
Flutter UI
   ├─► Firebase Auth ──► UID session
   │         │
   │         ├─► Firestore security rules
   │         ├─► RTDB security rules
   │         └─► Cloud Functions request.auth
   │
   ├─► Firestore (listings, users, payments, config)
   │         ▲
   │         │ Admin SDK
   │         │
   ├─► RTDB (chat) ──► sendChatNotification ──► FCM
   │
   ├─► Firebase Storage (media)
   │         ▲
   │         │ bundles + archives
   │
   ├─► Cloud Functions
   │         ├─► Razorpay API / webhooks
   │         ├─► Firestore writes (orders, membership, listings)
   │         ├─► RTDB cleanup
   │         └─► GCS bundles/archives
   │
   ├─► AdMob / Play Billing (client)
   └─► MapTiler / Google Maps (client)
```

| If removed | Breaks | Needs code | Needs config | Needs data migrate | Needs deploy | Needs tests |
| ---------- | ------ | ---------- | ------------ | ------------------ | ------------ | ----------- |
| Auth | Everything authenticated | Massive | OAuth/SMS | User IDs | Yes | Full |
| Firestore | Marketplace | Massive | Schema/RLS | Yes | Yes | Full |
| RTDB | Chat | Large | Realtime topology | Yes | Yes | Chat E2E |
| Storage | Images/bundles | Medium | Bucket/CDN | Yes | Yes | Upload/download |
| Functions | Payments, FCM, cron | Large | Secrets/cron | Partial | Yes | Payments |
| FCM | Offline chat alerts | Medium | Push certs | Tokens | Yes | Push |
| Razorpay | Monetization | Medium | Webhooks | Orders | Yes | Payments |

**Hidden dependencies:**
- Legacy collections still updated in `payment_service.js`
- Bundle public URL assumed by client bundle loading path
- `accountStatus == 'admin'` gate for moderation
- Wishlist still references legacy `hostel_listings` in places

---

## 18. Risk Assessment

| Component | Risk | Why |
| --------- | ---- | --- |
| Firestore data model | 🔴 | Entire product state |
| Auth Phone OTP | 🔴 | Account access + India SMS reliability |
| RTDB chat | 🔴 | Real-time UX + partition rules |
| Razorpay webhooks | 🔴 | Money / membership correctness |
| Cloud Functions rewrite | 🟡 | Many touch points; testable in staging |
| Storage media URLs | 🟡 | URL rewrite across documents |
| FCM | 🟡 | Keep FCM even in hybrid/full migrate |
| MapTiler / Maps | 🟢 | Already abstracted somewhat |
| Analytics (unused) | 🟢 | Dead dependency |
| Cron frequency change | 🟢 | Config-only optimization |

**Risk themes if migrating now:** breaking changes across Flutter SDK surface; downtime during Auth cutover; data-loss if dual-write incomplete; notification gaps; payment double-fulfill or missed fulfill; performance regressions on geo queries; deployment complexity without existing CI.

---

## 19. Feature-Parity Checklist

Project-specific features discovered:

- [ ] Phone OTP registration / login
- [ ] Google Sign-In
- [ ] Logout / session restore (splash)
- [ ] User profile create / edit
- [ ] Profile photo upload
- [ ] Phone number update / re-verify
- [ ] Unified listings CRUD (room, hostel, service, flatmate)
- [ ] Listing expiry + scheduled hide
- [ ] Plan pricing / day-wise prices
- [ ] Free listing / rewarded-ad unlock flows
- [ ] Premium membership / subscriptions
- [ ] Razorpay order create + verify + webhook fulfill
- [ ] In-app purchase path (mobile)
- [ ] AdMob banners / rewarded ads (non-web)
- [ ] Promo banners admin CRUD
- [ ] Homepage data bundles
- [ ] Geo / map search (Maps + geohash)
- [ ] MapTiler autocomplete
- [ ] Wishlist
- [ ] My listings management + media delete
- [ ] Real-time chat list + room + monthly partitions
- [ ] Chat push notifications (FCM)
- [ ] Online presence / skip-notify-when-in-chat
- [ ] Notification settings
- [ ] Rate limiting (listings / subscriptions / messages)
- [ ] Report content + admin moderation screen
- [ ] Feedback submission
- [ ] User settings document
- [ ] Chat partition archive + cleanup
- [ ] Security rules equivalent (Firestore + RTDB + Storage)
- [ ] Web + Android + iOS behavior parity
- [ ] Offline / cached listing reads (Firestore cache semantics)

---

## 20. Testing Strategy

### Do not declare success on compile alone

| Area | Tests required |
| ---- | -------------- |
| Auth | Phone OTP (device), Google Sign-In, token refresh |
| Authorization | Rules: owner write, public listing read, admin gates |
| CRUD | Listing create/update/hide; profile update |
| Queries | Type+visibility+createdAt; geo queries; my listings |
| Chat | Send/receive across two clients; partition key; size limit |
| Storage | Upload/download/delete image; banner upload |
| Notifications | Foreground / background / killed state FCM |
| Jobs | Manually trigger bundle, expiry, cleanup in staging |
| Payments | Test-mode Razorpay + webhook signature + idempotency |
| Ads | Rewarded unlock on Android (skip web) |
| Performance | Homepage cold start with/without bundle |

### What can / cannot be run in this audit environment

| Check | Status |
| ----- | ------ |
| Static repository audit | Done |
| Live GCP billing SKUs | **Cannot** — needs your Billing Console |
| `flutter test` / full device OTP | Requires local SDK, emulators, credentials |
| Production webhook hit | Must not run against prod without approval |

**Suggested local commands (when you approve execution):**

```bash
flutter analyze
flutter test
cd functions && npm test   # if tests added
firebase emulators:start
```

---

## 21. Migration Roadmap

### Phase 0 — Audit (this document)
No production changes. Collect Billing SKU export. Confirm Artifact Registry size.

### Phase 1 — Infrastructure (only if migrating)
Provision staging project (Supabase/R2/etc.). Never point production DNS/webhooks yet.

### Phase 2 — Database
Schema + ETL tooling + dual-write experiments on staging copies.

### Phase 3 — Authentication
UID-preserving import; staging OTP tests.

### Phase 4 — Storage
Copy buckets; URL rewrite tooling.

### Phase 5 — Backend
Port Functions; Razorpay webhook staging endpoint.

### Phase 6 — Frontend
Replace Firebase SDKs behind repositories; feature flags.

### Phase 7 — Testing
Full feature-parity checklist.

### Phase 8 — Production cutover
Maintenance window; dual-run; monitor payments & chat.

### Phase 9 — Verification
48–72h metrics: auth success, crash-free, payment fulfill rate, FCM delivery.

### Phase 10 — Firebase shutdown
Only after rollback window (recommended ≥ 30 days) and backups verified.

**For the recommended path (KEEP):** execute only **Phase 0 + in-place optimizations** (Section 6). Skip Phases 1–10.

---

## 22. Rollback Plan

| Scenario | Rollback |
| -------- | -------- |
| Cron/config optimization | Revert schedule in Functions and redeploy |
| Hybrid storage | Point clients back to Firebase download URLs; keep bucket |
| Full migration | Feature-flag back to Firebase; restore webhook URL to `handleRazorpayWebhookV2`; re-enable Auth providers; keep new system read-only |
| Data corruption | Restore from Firestore/RTDB export + GCS versioning |

**Do not delete Firebase projects, Auth users, or buckets as a “cleanup” step.**

---

## 23. Final Recommendation

### Recommendation: **KEEP FIREBASE** (optional light **OPTIMIZE**)

Not HYBRID. Not MIGRATE. Migration is not financially justified at **~₹17/month**.

### What is actually costing money

| Service | Cumulative | Avg / month | Cause in this project |
| ------- | ---------: | ----------: | --------------------- |
| Cloud Scheduler | ₹109.25 | ~₹13.2 | **4** `onSchedule` jobs; free tier = 3 jobs / billing account |
| Secret Manager | ₹27.98 | ~₹3.4 | Razorpay secrets (+ likely extra/old **versions**) |
| Cloud Storage | ₹2.00 | ~₹0.2 | Tiny overage on media/bundles |
| **Total** | **₹139.23** | **~₹17** | Ancillary GCP — not Firestore product fees |

### Is the cost recurring?

**Yes.** Scheduler jobs and active secret versions bill while they exist. Expect continued ~₹15–20/mo unless job/version counts drop. Exact month-by-month trend is **TBD** until Billing monthly export is pasted into §5.1.

### Can it be reduced to ₹0?

**Likely close to ₹0** without leaving Firebase:

1. Ensure ≤ **3** Cloud Scheduler jobs on the billing account (delete orphans; optionally merge schedules).
2. Destroy unused Secret Manager versions; stay ≤ **6** active versions account-wide.
3. Storage already negligible.

### Expected savings

| Action | Annual savings vs ₹204 run-rate |
| ------ | ------------------------------: |
| Do nothing (KEEP) | ₹0 |
| Optimize Scheduler + Secrets | up to **~₹200/year** |
| Full migration | **negative** (~₹25k+ spend) |

### Migration cost/complexity

Full rewrite of Auth, Firestore, RTDB chat, Functions, client SDKs: **months**, high payment/auth/chat risk. Annual infra would jump from **~₹200** to **≥ ₹25,000**.

### Whether migration is financially justified

**No.** Saving at most ~₹200/year of GCP noise does not justify months of engineering or a ~₹25k+/year alternate stack. Keep Firebase unless there is a non-cost architectural reason (compliance, multi-cloud mandate, etc.).

---

> **Current estimated monthly run-rate: ₹17**
>
> **Projected annual cost if unchanged: ₹204**

---

*Companions: [`FIREBASE_SERVICE_INVENTORY.md`](./FIREBASE_SERVICE_INVENTORY.md) · [`MIGRATION_CHECKLIST.md`](./MIGRATION_CHECKLIST.md)*
