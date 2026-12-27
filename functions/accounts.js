const admin = require("firebase-admin");
const {HttpsError} = require("firebase-functions/v2/https");

const OWNER_EMAIL = "livora.app@gmail.com";

/**
 * Signed in and not suspended.
 * @param {object} request
 * @return {Promise<string>} the user's ID
 */
async function requireActiveUser(request) {
  const uid = request.auth && request.auth.uid;
  if (!uid) throw new HttpsError("unauthenticated", "Sign in first.");
  const user = await admin.firestore().doc(`users/${uid}`).get();
  if (user.get("accountStatus") === "suspended") {
    throw new HttpsError("permission-denied", "This account is suspended.");
  }
  return uid;
}

/**
 * The same test as isAdmin() in firestore.rules.
 * @param {object} request
 * @return {Promise<string>} the admin's ID
 */
async function requireAdmin(request) {
  const auth = request.auth;
  if (!auth || !auth.uid) throw new HttpsError("unauthenticated", "Sign in first.");
  const token = auth.token || {};
  if (token.email === OWNER_EMAIL && token.email_verified === true) return auth.uid;
  const user = await admin.firestore().doc(`users/${auth.uid}`).get();
  if (user.get("accountStatus") !== "admin") {
    throw new HttpsError("permission-denied", "Admins only.");
  }
  return auth.uid;
}

module.exports = {requireActiveUser, requireAdmin};
