/**
 * Permanently deletes the signed-in user's own account and data.
 *
 * Kept on purpose: payment_orders and transactions (accounts), reports
 * (safety), messages inside other people's chats, and bills in a shared home.
 * Also the scrambled phone number of a used free listing, without the user's
 * ID, so deleting an account does not give a second free listing.
 */
const { onCall, HttpsError } = require("firebase-functions/v2/https");
const logger = require("firebase-functions/logger");
const admin = require("firebase-admin");
const { readEnvironment } = require("./environment");

const LISTINGS = ["listings", "room_listings", "hostel_listings", "service_listings", "roomRequests"];

/** Paths of files in our bucket that are linked anywhere inside [value]. */
function linkedFiles(value, bucketName, found = new Set()) {
  if (typeof value === "string") {
    const match = value.match(/\/v0\/b\/([^/]+)\/o\/([^?#]+)/);
    if (match && match[1] === bucketName) {
      try {
        found.add(decodeURIComponent(match[2]));
      } catch (_) {
        // Not a real file link
      }
    }
  } else if (Array.isArray(value)) {
    value.forEach((item) => linkedFiles(item, bucketName, found));
  } else if (value && typeof value === "object" && Object.getPrototypeOf(value) === Object.prototype) {
    Object.values(value).forEach((item) => linkedFiles(item, bucketName, found));
  }
  return found;
}

/** Safe to run again if an earlier try stopped halfway. */
async function deleteUserData(uid, { db, rtdb, bucket, auth }) {
  const userRef = db.collection("users").doc(uid);
  const [user, verification, ...groups] = await Promise.all([
    userRef.get(),
    userRef.collection("private").doc("verification").get(),
    ...LISTINGS.map((name) => db.collection(name).where("userId", "==", uid).get()),
  ]);
  const listings = groups.flatMap((group) => group.docs);

  // Files go first, while the documents linking to them still exist
  await bucket.deleteFiles({ prefix: `id_documents/${uid}/` });
  const idFiles = linkedFiles(
    [user.get("idDocumentUrl"), verification.get("documentUrl")], bucket.name);
  const files = linkedFiles([user.data(), ...listings.map((doc) => doc.data())], bucket.name);
  let unowned = 0;
  for (const path of new Set([...idFiles, ...files])) {
    const file = bucket.file(path);
    const [exists] = await file.exists();
    if (!exists) continue;
    const [metadata] = await file.getMetadata();
    const owner = metadata.metadata && metadata.metadata.owner;
    // Older uploads carry no owner. Anyone can paste a link into a listing, so
    // only delete those when they are this user's ID document.
    if (owner === uid || (!owner && idFiles.has(path))) {
      await file.delete({ ignoreNotFound: true });
    } else {
      unowned++;
    }
  }

  for (const doc of listings) await db.recursiveDelete(doc.ref);

  // Shared homes, including ones they moved out of. Flatmates keep the bills.
  const houses = await db.collection("houses").where(`names.${uid}`, ">", "").get();
  for (const house of houses.docs) {
    if (house.get("memberIds").every((member) => member === uid)) {
      await db.recursiveDelete(house.ref);
    } else {
      await house.ref.update({
        memberIds: admin.firestore.FieldValue.arrayRemove(uid),
        [`names.${uid}`]: "Former flatmate",
      });
    }
  }
  const claims = await db.collection("free_listing_claims").where("uid", "==", uid).get();
  await Promise.all(claims.docs.map((doc) => doc.ref.update({
    uid: admin.firestore.FieldValue.delete(),
    listingId: admin.firestore.FieldValue.delete(),
  })));
  await Promise.all([
    db.recursiveDelete(userRef),
    ...["user_settings", "vibe_profiles", "rate_limits", "email_otps"]
      .map((name) => db.collection(name).doc(uid).delete()),
    rtdb.ref(`users/${uid}`).remove(),
    rtdb.ref(`user_chats/${uid}`).remove(),
  ]);

  // Last, so the user can still sign in and retry if anything above failed
  try {
    await auth.deleteUser(uid);
  } catch (e) {
    if (e.code !== "auth/user-not-found") throw e;
  }
  return { listings: listings.length, unowned };
}

exports.deleteAccount = onCall(
  { maxInstances: 5, timeoutSeconds: 300, memory: "512MiB" },
  async (request) => {
    if (!request.auth) throw new HttpsError("unauthenticated", "Sign in first.");
    if (!request.data || request.data.confirm !== "DELETE") {
      throw new HttpsError("invalid-argument", "Deletion was not confirmed.");
    }
    try {
      const result = await deleteUserData(request.auth.uid, {
        db: admin.firestore(),
        rtdb: admin.database(),
        bucket: admin.storage().bucket(readEnvironment().storageBucket),
        auth: admin.auth(),
      });
      logger.info("Account deleted", result);
      return { deleted: true };
    } catch (e) {
      logger.error("Account deletion failed", { uid: request.auth.uid, reason: e.message });
      throw new HttpsError("internal", "Could not delete the account. Try again.");
    }
  },
);
exports.deleteUserData = deleteUserData;
