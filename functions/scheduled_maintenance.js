const admin = require("firebase-admin");
const logger = require("firebase-functions/logger");
const {FieldValue} = require("firebase-admin/firestore");
const {runChatCleanup} = require("./chat_cleanup");
const {expireListingsNow} = require("./listing_expiry");
const {reconcilePaymentsNow} = require("./payment_service");

/** Archives old chat messages once a month. The month is saved after it worked. */
async function cleanUpChatsMonthly(cleanUp) {
  const month = new Intl.DateTimeFormat("en-CA",
      {timeZone: "Asia/Kolkata", year: "numeric", month: "2-digit"}).format(new Date());
  const ref = admin.firestore().doc("system/maintenance");
  if ((await ref.get()).get("chatCleanupMonth") === month) return;
  await cleanUp();
  await ref.set({chatCleanupMonth: month, chatCleanupAt: FieldValue.serverTimestamp()},
      {merge: true});
}

/** Every 15 minutes: finds missed payments, ends expired listings, tidies chats. */
async function runMaintenance(_event, cleanUp = runChatCleanup) {
  // None may stop the others, but a failure must show up in monitoring
  const results = await Promise.allSettled(
      [reconcilePaymentsNow(), expireListingsNow(), cleanUpChatsMonthly(cleanUp)]);
  const failed = results.filter((r) => r.status === "rejected");
  failed.forEach((r) => logger.error("Maintenance failed", r.reason));
  if (failed.length) throw failed[0].reason;
}

module.exports = {runMaintenance};
