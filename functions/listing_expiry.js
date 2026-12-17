const admin = require("firebase-admin");
const { onCall, HttpsError } = require("firebase-functions/v2/https");
const logger = require("firebase-functions/logger");

const db = admin.firestore();

const PAGE_SIZE = 400;
const MAX_PAGES = 25; // Safety cap per run (~10k docs)

/**
 * Hide listings whose expiryDate is before now.
 * Does not hard-delete documents.
 * @return {Promise<{hidden: number, pages: number}>}
 */
async function expireListingsNow() {
  const now = admin.firestore.Timestamp.now();
  let hidden = 0;
  let pages = 0;
  let lastDoc = null;

  logger.info("Starting listing expiry", { cutoff: now.toDate().toISOString() });

  while (pages < MAX_PAGES) {
    let query = db
      .collection("listings")
      .where("visibility", "==", true)
      .where("expiryDate", "<", now)
      .orderBy("expiryDate", "asc")
      .limit(PAGE_SIZE);

    if (lastDoc) {
      query = query.startAfter(lastDoc);
    }

    const snapshot = await query.get();
    if (snapshot.empty) {
      break;
    }

    const batch = db.batch();
    snapshot.docs.forEach((doc) => {
      batch.update(doc.ref, {
        visibility: false,
        status: "expired",
        expiredAt: admin.firestore.FieldValue.serverTimestamp(),
      });
    });
    await batch.commit();

    hidden += snapshot.docs.length;
    pages += 1;
    lastDoc = snapshot.docs[snapshot.docs.length - 1];

    logger.info("Expired listings page", { page: pages, batchSize: snapshot.size, hidden });

    if (snapshot.size < PAGE_SIZE) {
      break;
    }
  }

  logger.info("Listing expiry completed", { hidden, pages });
  return { hidden, pages };
}

/**
 * Manual callable for ops/testing. Requires authentication.
 */
exports.expireListingsManual = onCall({ maxInstances: 1 }, async (request) => {
  if (!request.auth) {
    throw new HttpsError("unauthenticated", "Authentication required");
  }

  const userDoc = await db.collection("users").doc(request.auth.uid).get();
  if (!userDoc.exists || userDoc.data().accountStatus !== "admin") {
    throw new HttpsError("permission-denied", "Admin only");
  }

  try {
    const result = await expireListingsNow();
    return { success: true, ...result };
  } catch (error) {
    logger.error("expireListingsManual failed", error);
    throw new HttpsError("internal", error.message);
  }
});

exports.expireListingsNow = expireListingsNow;
