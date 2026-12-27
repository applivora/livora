/**
 * One free listing per verified phone number, ever.
 *
 * The claim is stored under a keyed hash of the number, so it outlives the
 * account without keeping the number itself. Changing the key would let every
 * number claim again.
 */
const crypto = require("crypto");
const admin = require("firebase-admin");
const {onCall, HttpsError} = require("firebase-functions/v2/https");
const {defineSecret} = require("firebase-functions/params");
const {requireActiveUser} = require("./accounts");
const {activation} = require("./listing_state");

const FREE_DAYS = 7;
const PHONE_KEY = defineSecret("FREE_LISTING_PHONE_KEY");

/** The phone number Firebase confirmed by SMS, never one typed into a form. */
function claimId(request) {
  const phone = request.auth.token && request.auth.token.phone_number;
  if (!phone) {
    throw new HttpsError("failed-precondition", "Verify your phone number first.");
  }
  const key = PHONE_KEY.value();
  if (!key) throw new HttpsError("internal", "Free listings are not set up.");
  return crypto.createHmac("sha256", key).update(phone).digest("hex");
}

exports.claimFreeListing = onCall({maxInstances: 10, secrets: [PHONE_KEY]}, async (request) => {
  const uid = await requireActiveUser(request);
  const listingId = request.data && request.data.listingId;
  if (typeof listingId !== "string" || !listingId || listingId.includes("/")) {
    throw new HttpsError("invalid-argument", "Choose a listing.");
  }
  const db = admin.firestore();
  const claims = db.collection("free_listing_claims");
  const claimRef = claims.doc(claimId(request));
  const listingRef = db.collection("listings").doc(listingId);

  const until = await db.runTransaction(async (tx) => {
    const [claim, earlier, doc] = await Promise.all([
      tx.get(claimRef), tx.get(claims.where("uid", "==", uid).limit(1)), tx.get(listingRef)]);
    if (!doc.exists) throw new HttpsError("not-found", "This listing no longer exists.");
    const listing = doc.data();
    if (listing.userId !== uid) {
      throw new HttpsError("permission-denied", "This is not your listing.");
    }
    if (claim.exists || !earlier.empty) {
      throw new HttpsError("already-exists", "Your free listing has been used.");
    }
    if (listing.hidden === true || listing.visibility === true || listing.activatedAt) {
      throw new HttpsError("failed-precondition", "Only a new listing can be free.");
    }
    const {period, fields} = activation(listing,
        {days: FREE_DAYS, planId: "free", paymentStatus: "free"});
    tx.create(claimRef, {uid, listingId, claimedAt: admin.firestore.Timestamp.now()});
    tx.update(listingRef, fields);
    return period.until;
  });
  return {active: true, expiresAt: until.toMillis()};
});

/** Lets the app show the free option only to people who can use it. */
exports.getFreeListingStatus = onCall({maxInstances: 10, secrets: [PHONE_KEY]},
    async (request) => {
      const uid = await requireActiveUser(request);
      if (!request.auth.token.phone_number) {
        return {available: false, needsPhone: true, days: FREE_DAYS};
      }
      const claims = admin.firestore().collection("free_listing_claims");
      const [claim, earlier] = await Promise.all([
        claims.doc(claimId(request)).get(), claims.where("uid", "==", uid).limit(1).get()]);
      return {available: !claim.exists && earlier.empty, needsPhone: false, days: FREE_DAYS};
    });
