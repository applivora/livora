/**
 * Cloud Functions for Firebase — Livora
 * Node.js 22 / Functions v2
 */

const {setGlobalOptions} = require("firebase-functions");
const {onCall} = require("firebase-functions/v2/https");
const logger = require("firebase-functions/logger");

const admin = require("firebase-admin");
const {readEnvironment} = require("./environment");
admin.initializeApp({databaseURL: readEnvironment().databaseURL});

setGlobalOptions({maxInstances: 10});

// Chat
const chat = require("./chat");
exports.startChat = chat.startChat;
exports.sendChatNotification = chat.sendChatNotification;

// Moderation
const moderation = require("./moderation");
exports.moderateListing = moderation.moderateListing;
exports.setUserSuspended = moderation.setUserSuspended;

// Rate limiting
const rateLimiter = require("./rate_limiter");

exports.checkRateLimit = onCall({maxInstances: 5}, async (request) => {
  const {action} = request.data;
  const userId = request.auth?.uid;

  if (!userId) {
    throw new Error("Authentication required");
  }

  if (!action || !["listings", "subscriptions", "messages"].includes(action)) {
    throw new Error("Invalid action. Must be: listings, subscriptions, or messages");
  }

  const result = await rateLimiter.checkRateLimit(userId, action);
  logger.info(`Rate limit check for ${userId} (${action}): ${result.allowed ? "allowed" : "blocked"}`);

  return result;
});

exports.getRateLimitStatus = onCall({maxInstances: 5}, async (request) => {
  const {action} = request.data;
  const userId = request.auth?.uid;

  if (!userId) {
    throw new Error("Authentication required");
  }

  return rateLimiter.getRateLimitStatus(userId, action);
});

// Reporting
const reportHandler = require("./report_handler");
exports.reportContent = reportHandler.reportContent;
exports.getReports = reportHandler.getReports;

// Payments
const paymentService = require("./payment_service");
exports.createPaymentOrder = paymentService.createPaymentOrder;
exports.verifyPaymentSignature = paymentService.verifyPaymentSignature;
exports.handleRazorpayWebhook = paymentService.handleRazorpayWebhook;
exports.handleRazorpayWebhookV2 = paymentService.handleRazorpayWebhookV2;

// One free listing per phone number
const freeListing = require("./free_listing");
exports.claimFreeListing = freeListing.claimFreeListing;
exports.getFreeListingStatus = freeListing.getFreeListingStatus;

// Account deletion
exports.deleteAccount = require("./delete_account").deleteAccount;

// Email verification codes. Uncomment after setting the BREVO_API_KEY secret:
// while it is missing, loading this file blocks every functions deploy.
// const emailOtp = require("./email_otp");
// exports.requestEmailOtp = emailOtp.requestEmailOtp;
// exports.verifyEmailOtp = emailOtp.verifyEmailOtp;

// Listing expiry (manual callable)
const listingExpiry = require("./listing_expiry");
exports.expireListingsManual = listingExpiry.expireListingsManual;

// Chat cleanup (monthly schedule + manual callable)
const chatCleanup = require("./chat_cleanup");
exports.cleanupOldChatPartitions = chatCleanup.cleanupOldChatPartitions;
exports.cleanupChatPartitionsManual = chatCleanup.cleanupChatPartitionsManual;

// Bundle (manual callable only — scheduled via scheduledMaintenance)
const bundleGenerator = require("./bundle_generator");
exports.generateBundleManual = bundleGenerator.generateBundleManual;

// Homepage bundle every 6 hours; payment recovery and expiry every 15 minutes
const scheduledMaintenance = require("./scheduled_maintenance");
exports.scheduledMaintenance = scheduledMaintenance.scheduledMaintenance;
exports.recoverAndExpire = scheduledMaintenance.recoverAndExpire;
