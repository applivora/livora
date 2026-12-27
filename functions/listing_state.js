/**
 * The only code that makes a listing live.
 * draft -> payment_pending -> active -> expired
 */
const {FieldValue, Timestamp} = require("firebase-admin/firestore");

const DAY_MS = 24 * 60 * 60 * 1000;

/**
 * A new stretch of time. Time that is still running is kept.
 * @param {?Timestamp} currentEnd
 * @param {number} days
 * @return {{from: Timestamp, until: Timestamp}}
 */
function addDays(currentEnd, days) {
  const now = Date.now();
  // Older documents may hold the date as text, which counts as no time left
  const end = currentEnd && currentEnd.toMillis ? currentEnd.toMillis() : 0;
  const from = Math.max(now, end);
  return {from: Timestamp.fromMillis(from), until: Timestamp.fromMillis(from + days * DAY_MS)};
}

/**
 * @param {object} listing the current document
 * @param {object} entitlement what was bought or claimed
 * @return {{period: object, fields: object}}
 */
function activation(listing, {days, planId, paymentStatus, orderId = null}) {
  const live = listing.visibility === true && listing.status === "active";
  const period = addDays(live ? listing.expiryDate : null, days);
  const paid = paymentStatus === "completed";
  return {period, fields: {
    status: "active",
    visibility: true,
    paymentStatus,
    selectedPlan: planId,
    expiryDate: period.until,
    promotion: paid ?
      {isPromoted: true, level: 1, until: period.until} : {isPromoted: false, level: 0},
    payment: {planId, orderId, paidAt: paid ? FieldValue.serverTimestamp() : null},
    createdAt: FieldValue.serverTimestamp(), // Feeds sort by this
    activatedAt: FieldValue.serverTimestamp(),
    updatedAt: FieldValue.serverTimestamp(),
    expiredAt: FieldValue.delete(),
  }};
}

module.exports = {DAY_MS, addDays, activation};
