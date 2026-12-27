/**
 * Phase 1 data move. Shows what would change; add --apply to change it.
 *
 *   GCLOUD_PROJECT=<project> node scripts/migrate_phase1.js [--apply]
 *
 * - contact details and push tokens leave the user documents
 * - the old premium list (users.plans) is removed
 * - phoneVerified is taken from Firebase Auth
 * - listings lose e-mail addresses, and ones that were live are marked so
 *   they cannot be claimed as a free first listing
 * Safe to run again.
 */
const PUBLIC_TO = {email: "contact", phone: "contact", fcmToken: "device"};
const DROP = ["currentChatRoom", "lastTokenUpdate", "plans", "isPremium"];

async function migrate({db, rtdb, auth, FieldValue, apply}) {
  const count = {users: 0, listings: 0, tokens: 0};
  for (const user of (await db.collection("users").get()).docs) {
    const data = user.data();
    const changes = {};
    const moves = {};
    for (const [field, doc] of Object.entries(PUBLIC_TO)) {
      if (!(field in data)) continue;
      if (data[field]) moves[doc] = {...moves[doc], [field]: data[field]};
      changes[field] = FieldValue.delete();
    }
    for (const field of DROP) if (field in data) changes[field] = FieldValue.delete();
    const account = await auth.getUser(user.id).catch((e) => {
      if (e.code === "auth/user-not-found") return null;
      throw e;
    });
    const verified = Boolean(account && account.phoneNumber);
    if ((data.phoneVerified === true) !== verified) changes.phoneVerified = verified;
    if (!Object.keys(changes).length) continue;
    count.users++;
    if (!apply) continue;
    await db.runTransaction(async (tx) => {
      const refs = Object.keys(moves).map((doc) => user.ref.collection("private").doc(doc));
      const current = await Promise.all(refs.map((ref) => tx.get(ref)));
      // Anything already saved by the new app is newer, so it wins
      refs.forEach((ref, i) => tx.set(ref, {...moves[ref.id], ...current[i].data()}));
      tx.update(user.ref, changes);
    });
  }
  for (const listing of (await db.collection("listings").get()).docs) {
    const data = listing.data();
    const changes = {};
    if ("email" in data) changes.email = FieldValue.delete();
    const wasLive = data.visibility === true || data.payment || data.expiredAt ||
      ["active", "expired"].includes(data.status) || data.paymentStatus === "completed";
    if (wasLive && !data.activatedAt) changes.activatedAt = data.createdAt || new Date();
    if (!wasLive && "expiryDate" in data) changes.expiryDate = FieldValue.delete();
    if (!Object.keys(changes).length) continue;
    count.listings++;
    if (apply) await listing.ref.update(changes);
  }
  const people = (await rtdb.ref("users").get()).val() || {};
  for (const [uid, value] of Object.entries(people)) {
    if (!value || !("fcmToken" in value)) continue;
    count.tokens++;
    if (apply) await rtdb.ref(`users/${uid}`).update({fcmToken: null, lastTokenUpdate: null});
  }
  return count;
}

module.exports = {migrate};

if (require.main === module) {
  const admin = require("firebase-admin");
  const {readEnvironment} = require("../environment");
  const environment = readEnvironment();
  admin.initializeApp({projectId: environment.projectId, databaseURL: environment.databaseURL});
  const apply = process.argv.includes("--apply");
  migrate({db: admin.firestore(), rtdb: admin.database(), auth: admin.auth(),
    FieldValue: admin.firestore.FieldValue, apply})
      .then((count) => {
        console.log(`${apply ? "Changed" : "Would change"} in ${environment.projectId}:`, count);
        process.exit(0);
      })
      .catch((e) => {
        console.error(e);
        process.exit(1);
      });
}
