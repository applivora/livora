const {onSchedule} = require("firebase-functions/v2/scheduler");
const {defineSecret} = require("firebase-functions/params");
const logger = require("firebase-functions/logger");
const {generateHomepageBundleNow} = require("./bundle_generator");
const {expireListingsNow} = require("./listing_expiry");
const {reconcilePaymentsNow} = require("./payment_service");

/** Homepage bundle. */
exports.scheduledMaintenance = onSchedule({
  schedule: "0 */6 * * *",
  timeZone: "Asia/Kolkata",
  maxInstances: 1,
}, async () => {
  await generateHomepageBundleNow();
});

/** Finds payments that were not applied, and takes down expired listings. */
exports.recoverAndExpire = onSchedule({
  schedule: "*/15 * * * *",
  timeZone: "Asia/Kolkata",
  maxInstances: 1,
  secrets: [defineSecret("RAZORPAY_KEY_SECRET")],
}, async () => {
  // Neither may stop the other, but a failure must show up in monitoring
  const results = await Promise.allSettled([reconcilePaymentsNow(), expireListingsNow()]);
  const failed = results.filter((r) => r.status === "rejected");
  failed.forEach((r) => logger.error("recoverAndExpire failed", r.reason));
  if (failed.length) throw failed[0].reason;
});
