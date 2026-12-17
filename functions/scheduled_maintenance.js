const { onSchedule } = require("firebase-functions/v2/scheduler");
const logger = require("firebase-functions/logger");
const { generateHomepageBundleNow } = require("./bundle_generator");
const { expireListingsNow } = require("./listing_expiry");
const { retryFailedFulfillmentsNow } = require("./payment_service");

/**
 * Single scheduled job (counts as 1 Cloud Scheduler job).
 * Runs every 6 hours: homepage bundle + payment retries + listing expiry.
 */
exports.scheduledMaintenance = onSchedule({
  schedule: "0 */6 * * *",
  timeZone: "Asia/Kolkata",
  maxInstances: 1,
}, async () => {
  const results = {
    bundle: null,
    fulfillments: null,
    expiry: null,
    errors: [],
  };

  logger.info("scheduledMaintenance started");

  try {
    results.bundle = await generateHomepageBundleNow();
  } catch (error) {
    logger.error("scheduledMaintenance bundle failed", error);
    results.errors.push({ step: "bundle", message: error.message });
  }

  try {
    results.fulfillments = await retryFailedFulfillmentsNow();
  } catch (error) {
    logger.error("scheduledMaintenance fulfillment retry failed", error);
    results.errors.push({ step: "fulfillments", message: error.message });
  }

  try {
    results.expiry = await expireListingsNow();
  } catch (error) {
    logger.error("scheduledMaintenance listing expiry failed", error);
    results.errors.push({ step: "expiry", message: error.message });
    // Re-throw expiry failures so Scheduler surfaces the failure
    throw error;
  }

  logger.info("scheduledMaintenance completed", results);
  return results;
});
