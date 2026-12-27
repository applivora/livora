/** What admins can do to listings and accounts. Every action is logged. */
const admin = require("firebase-admin");
const {onCall, HttpsError} = require("firebase-functions/v2/https");
const {FieldValue} = require("firebase-admin/firestore");
const {requireAdmin} = require("./accounts");

const SUSPENDED = "suspension";

function idFrom(value) {
  if (typeof value !== "string" || !value || value.length > 128 || /[/.#$[\]]/.test(value)) {
    throw new HttpsError("invalid-argument", "Missing or invalid ID.");
  }
  return value;
}

const reasonFrom = (value) => String(value || "").trim().slice(0, 500);

/** Listings come back live only if their paid time is still running. */
function restored(listing) {
  const running = listing.status === "active" && listing.expiryDate &&
    listing.expiryDate.toMillis && listing.expiryDate.toMillis() > Date.now();
  return {
    visibility: Boolean(running),
    ...(listing.status === "active" && !running ? {status: "expired"} : {}),
    hidden: FieldValue.delete(), hiddenBy: FieldValue.delete(),
    hiddenReason: FieldValue.delete(), hiddenAt: FieldValue.delete(),
  };
}

const hiding = (by, reason) => ({visibility: false, hidden: true, hiddenBy: by,
  hiddenReason: reason, hiddenAt: FieldValue.serverTimestamp()});

const entry = (adminId, action, target, reason) =>
  ({adminId, action, target, reason, at: FieldValue.serverTimestamp()});

exports.moderateListing = onCall({maxInstances: 5}, async (request) => {
  const adminId = await requireAdmin(request);
  const data = request.data || {};
  const listingId = idFrom(data.listingId);
  if (!["hide", "restore"].includes(data.action)) {
    throw new HttpsError("invalid-argument", "Choose hide or restore.");
  }
  const db = admin.firestore();
  const ref = db.collection("listings").doc(listingId);
  const reason = reasonFrom(data.reason);
  await db.runTransaction(async (tx) => {
    const listing = (await tx.get(ref)).data();
    if (!listing) throw new HttpsError("not-found", "This listing no longer exists.");
    if (data.action === "restore" && listing.hiddenBy === SUSPENDED) {
      throw new HttpsError("failed-precondition", "Restore the account instead.");
    }
    if (data.action === "restore" && listing.hidden !== true) return;
    tx.update(ref, data.action === "hide" ? hiding(adminId, reason) : restored(listing));
    tx.create(db.collection("admin_audit_log").doc(),
        entry(adminId, `listing_${data.action}`, listingId, reason));
  });
  return {success: true};
});

exports.setUserSuspended = onCall({maxInstances: 5}, async (request) => {
  const adminId = await requireAdmin(request);
  const data = request.data || {};
  const uid = idFrom(data.userId);
  const suspend = data.suspended;
  if (typeof suspend !== "boolean") {
    throw new HttpsError("invalid-argument", "Say whether to suspend or restore.");
  }
  if (uid === adminId) throw new HttpsError("failed-precondition", "This is your own account.");
  const db = admin.firestore();
  const reason = reasonFrom(data.reason);
  const userRef = db.collection("users").doc(uid);
  await db.runTransaction(async (tx) => {
    const user = await tx.get(userRef);
    if (!user.exists) throw new HttpsError("not-found", "This account no longer exists.");
    if (user.get("accountStatus") === "admin") {
      throw new HttpsError("failed-precondition", "Admins cannot be suspended.");
    }
    tx.update(userRef, suspend ?
      {accountStatus: "suspended", suspendedAt: FieldValue.serverTimestamp()} :
      {accountStatus: "active", suspendedAt: FieldValue.delete()});
    tx.create(db.collection("admin_audit_log").doc(),
        entry(adminId, suspend ? "user_suspend" : "user_restore", uid, reason));
  });
  // The chat rules cannot read Firestore, so they need their own copy
  await admin.database().ref(`suspended/${uid}`).set(suspend ? true : null);

  const listings = await db.collection("listings").where("userId", "==", uid).get();
  await Promise.all(listings.docs.map((doc) => db.runTransaction(async (tx) => {
    const listing = (await tx.get(doc.ref)).data();
    if (!listing) return;
    if (suspend && listing.visibility === true) {
      tx.update(doc.ref, hiding(SUSPENDED, reason));
    } else if (!suspend && listing.hiddenBy === SUSPENDED) {
      tx.update(doc.ref, restored(listing));
    }
  })));
  return {success: true};
});
