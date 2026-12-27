const admin = require("firebase-admin");
const {HttpsError} = require("firebase-functions/v2/https");
const logger = require("firebase-functions/logger");
const {Timestamp} = require("firebase-admin/firestore");

const HOUR_MS = 60 * 60 * 1000;
const LIMITS = {
  listings: {limit: 5, hours: 24},
  subscriptions: {limit: 5, hours: 24 * 30},
  messages: {limit: 50, hours: 1},
};

/** Counts one use of an action, and says whether it was still allowed. */
exports.checkRateLimit = async (request) => {
  const uid = request.auth && request.auth.uid;
  if (!uid) throw new HttpsError("unauthenticated", "Sign in first.");
  const action = request.data && request.data.action;
  if (!Object.hasOwn(LIMITS, action || "")) {
    throw new HttpsError("invalid-argument", "Unknown limit.");
  }
  const {limit, hours} = LIMITS[action];
  const db = admin.firestore();
  const ref = db.collection("rate_limits").doc(uid);
  try {
    return await db.runTransaction(async (tx) => {
      const saved = ((await tx.get(ref)).data() || {})[action];
      const running = saved && saved.resetAt && saved.resetAt.toMillis() > Date.now();
      const resetAt = running ? saved.resetAt : Timestamp.fromMillis(Date.now() + hours * HOUR_MS);
      const used = running ? saved.count : 0;
      const allowed = used < limit;
      if (allowed) tx.set(ref, {[action]: {count: used + 1, resetAt, limit}}, {merge: true});
      return {allowed, remaining: allowed ? limit - used - 1 : 0,
        resetAt: resetAt.toDate().toISOString(), limit};
    });
  } catch (e) {
    // Our own fault must not stop anyone from posting
    logger.error("Rate limit check failed", e);
    return {allowed: true, remaining: -1, resetAt: new Date().toISOString(), limit: -1};
  }
};
