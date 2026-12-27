/**
 * Livora's Cloud Functions. There are three, to stay within Google's free
 * limits and the CPU limit per region:
 *
 * - api: everything the app calls. Sent as {name, data}; names are below.
 * - handleRazorpayWebhookV2: called by Razorpay, so its address must not change.
 * - scheduledMaintenance: the only scheduled job.
 */
const admin = require("firebase-admin");
const {setGlobalOptions} = require("firebase-functions");
const {onCall, onRequest, HttpsError} = require("firebase-functions/v2/https");
const {onSchedule} = require("firebase-functions/v2/scheduler");
const {readEnvironment} = require("./environment");
const {APP_SECRETS} = require("./secrets");

admin.initializeApp({databaseURL: readEnvironment().databaseURL});
setGlobalOptions({secrets: [APP_SECRETS]});

const chat = require("./chat");
const emailOtp = require("./email_otp");
const freeListing = require("./free_listing");
const moderation = require("./moderation");
const payments = require("./payment_service");
const reports = require("./report_handler");

/** Each one checks who is calling. */
const ACTIONS = new Map(Object.entries({
  startChat: chat.startChat,
  sendChatNotification: chat.sendChatNotification,
  createPaymentOrder: payments.createPaymentOrder,
  verifyPaymentSignature: payments.verifyPaymentSignature,
  claimFreeListing: freeListing.claimFreeListing,
  getFreeListingStatus: freeListing.getFreeListingStatus,
  checkRateLimit: require("./rate_limiter").checkRateLimit,
  reportContent: reports.reportContent,
  deleteAccount: require("./delete_account").deleteAccount,
  requestEmailOtp: emailOtp.requestEmailOtp,
  verifyEmailOtp: emailOtp.verifyEmailOtp,
  // Admins only
  getReports: reports.getReports,
  moderateListing: moderation.moderateListing,
  setUserSuspended: moderation.setUserSuspended,
}));

// Deleting an account can take minutes and needs the memory
exports.api = onCall({maxInstances: 10, timeoutSeconds: 300, memory: "512MiB"}, (request) => {
  const {name, data} = request.data || {};
  const action = ACTIONS.get(name);
  if (!action) throw new HttpsError("invalid-argument", "Unknown action.");
  return action({...request, data});
});

exports.handleRazorpayWebhookV2 = onRequest({maxInstances: 5}, payments.handleRazorpayWebhook);

exports.scheduledMaintenance = onSchedule({
  schedule: "*/15 * * * *",
  timeZone: "Asia/Kolkata",
  maxInstances: 1,
  timeoutSeconds: 540,
}, require("./scheduled_maintenance").runMaintenance);
