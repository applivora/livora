# Cost Reduction Checklist — Livora

Keep Firebase. Keep monthly GCP ancillary cost near **₹0–₹5**.

---

## After every functions deploy

- [ ] Confirm Cloud Scheduler shows **only 2** Livora jobs: `scheduledMaintenance`, `cleanupOldChatPartitions`
- [ ] Delete leftover Scheduler jobs for removed exports (`generateHomepageBundle`, `retryFailedFulfillments`, `deleteExpiredListings`) if they still appear
- [ ] Confirm `RAZORPAY_KEY_ID` is set as a Functions **string/env param** (not only as an old Secret Manager secret)
- [ ] Avoid unnecessary redeploys (Artifact Registry growth)

---

## Secret Manager hygiene (quarterly)

- [ ] Keep only **enabled current versions** of `RAZORPAY_KEY_SECRET` and `RAZORPAY_WEBHOOK_SECRET`
- [ ] Destroy disabled/old versions
- [ ] Confirm billing account ≤ **6** active secret versions total
- [ ] Never put Class A secrets in Flutter / git

---

## Storage hygiene (quarterly)

- [ ] Confirm `chat_archives/` growth is acceptable
- [ ] Optional: GCS lifecycle delete archives after 365 days
- [ ] Do not delete the default Firebase bucket

---

## Functional health (monthly)

- [ ] Call `expireListingsManual` (auth) or inspect logs of `scheduledMaintenance` for expiry counts
- [ ] Call `cleanupChatPartitionsManual` after creating a test old partition, or review monthly job logs
- [ ] Call `generateBundleManual` if homepage bundle URL 404s
- [ ] Confirm composite Firestore index `visibility + expiryDate` is Enabled

---

## Billing alerts

- [ ] Budget alert at **₹50/month**
- [ ] Review SKUs: Cloud Scheduler, Secret Manager, Cloud Storage

---

## Do not do for cost savings

- [ ] Do not migrate off Firebase for ~₹17/mo historical burn
- [ ] Do not remove Razorpay Secret Manager secrets
- [ ] Do not disable listing expiry or chat cleanup
- [ ] Do not weaken security rules

---

## Expected costs

| Period | Target |
| ------ | -----: |
| Monthly run-rate | ₹0–₹5 |
| Annual | ₹0–₹60 |
| Historical (Dec 2025–Aug 2026) | ₹139.23 cumulative (reference only) |
