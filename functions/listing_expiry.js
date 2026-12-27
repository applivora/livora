const admin = require("firebase-admin");
const {onCall, HttpsError} = require("firebase-functions/v2/https");
const logger = require("firebase-functions/logger");
const {FieldValue, Timestamp} = require("firebase-admin/firestore");
const {requireAdmin} = require("./accounts");

const PAGE_SIZE = 200;
const MAX_PAGES = 25; // Per run; the next run continues

/**
 * Takes listings down once their time is over. Nothing is deleted.
 * @return {Promise<{hidden: number, pages: number}>}
 */
async function expireListingsNow() {
  const db = admin.firestore();
  let hidden = 0;
  let pages = 0;
  while (pages < MAX_PAGES) {
    const due = await db.collection("listings").where("visibility", "==", true)
        .where("expiryDate", "<", Timestamp.now()).orderBy("expiryDate").limit(PAGE_SIZE).get();
    if (due.empty) break;
    pages++;
    const results = await Promise.all(due.docs.map((doc) => db.runTransaction(async (tx) => {
      // Read again: it may have been relisted a moment ago
      const listing = (await tx.get(doc.ref)).data();
      if (!listing || listing.visibility !== true ||
          listing.expiryDate.toMillis() > Date.now()) return 0;
      tx.update(doc.ref, {visibility: false, status: "expired",
        expiredAt: FieldValue.serverTimestamp()});
      return 1;
    })));
    hidden += results.reduce((a, b) => a + b, 0);
    if (due.size < PAGE_SIZE) break;
  }
  logger.info("Listing expiry completed", {hidden, pages});
  return {hidden, pages};
}

/** For admins, to run it without waiting for the schedule. */
exports.expireListingsManual = onCall({maxInstances: 1}, async (request) => {
  await requireAdmin(request);
  try {
    return {success: true, ...await expireListingsNow()};
  } catch (e) {
    logger.error("expireListingsManual failed", e);
    throw new HttpsError("internal", "Could not expire listings.");
  }
});

exports.expireListingsNow = expireListingsNow;
