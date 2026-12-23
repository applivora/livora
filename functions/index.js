/**
 * Cloud Functions for Firebase — Livora
 * Node.js 22 / Functions v2
 */

const { setGlobalOptions } = require("firebase-functions");
const { onCall } = require("firebase-functions/v2/https");
const logger = require("firebase-functions/logger");

const admin = require("firebase-admin");
admin.initializeApp({
  databaseURL: process.env.FIREBASE_DATABASE_URL || "https://application-livora-default-rtdb.firebaseio.com",
});

const db = admin.firestore();
const messaging = admin.messaging();
const functionCache = require("./function_cache");

setGlobalOptions({ maxInstances: 10 });

// Callable: send chat push notifications
exports.sendChatNotification = onCall(
  { maxInstances: 10 },
  async (request) => {
    const startTime = Date.now();
    try {
      const { receiverId, senderId, senderName, message, chatRoomId } = request.data;

      if (!request.auth || !request.auth.uid) {
        throw new Error("Authentication required");
      }
      if (senderId !== request.auth.uid) {
        throw new Error("Sender ID mismatch - cannot send notifications as another user");
      }

      if (!receiverId || !senderId || !senderName || !message || !chatRoomId) {
        throw new Error("Missing required parameters: receiverId, senderId, " +
          "senderName, message, chatRoomId");
      }

      logger.info(`Sending notification to ${receiverId} from ${senderName}`);

      let receiverData = functionCache.getUser(receiverId);

      if (!receiverData) {
        const receiverDoc = await db.collection("users").doc(receiverId).get();

        if (!receiverDoc.exists) {
          logger.info(`Receiver ${receiverId} not found`);
          return { success: false, error: "Receiver not found" };
        }

        receiverData = receiverDoc.data();
        functionCache.cacheUser(receiverId, receiverData);
      } else {
        logger.info(`User ${receiverId} loaded from cache`);
      }

      if (receiverData.isOnline && receiverData.currentChatRoom) {
        const currentChatRoom = receiverData.currentChatRoom;
        if (currentChatRoom.includes(senderId)) {
          logger.info(`Receiver ${receiverId} is currently in chat with ` +
            `${senderId}, skipping notification`);
          return {
            success: true,
            skipped: true,
            reason: "User is in chat with sender",
          };
        }
      }

      const fcmToken = receiverData.fcmToken;

      if (!fcmToken) {
        logger.info(`No FCM token found for receiver ${receiverId}`);
        return { success: false, error: "Receiver has no FCM token" };
      }

      const notificationMessage = {
        token: fcmToken,
        notification: {
          title: senderName,
          body: message,
        },
        data: {
          type: "chat_message",
          senderId: senderId,
          senderName: senderName,
          chatRoomId: chatRoomId,
          message: message,
          click_action: "FLUTTER_NOTIFICATION_CLICK",
        },
        android: {
          notification: {
            channelId: "chat_notifications",
            priority: "high",
            defaultSound: true,
            defaultVibrateTimings: true,
          },
        },
        apns: {
          payload: {
            aps: {
              sound: "default",
              badge: 1,
            },
          },
        },
      };

      const response = await messaging.send(notificationMessage);
      logger.info(`Successfully sent notification: ${response}`);

      const executionTime = Date.now() - startTime;
      logger.info(`Function execution time: ${executionTime}ms`);

      return { success: true, messageId: response, executionTime };
    } catch (error) {
      const executionTime = Date.now() - startTime;
      logger.error("Error sending notification:", error);
      logger.info(`Function execution time (failed): ${executionTime}ms`);
      throw new Error(`Failed to send notification: ${error.message}`);
    }
  },
);

// Rate limiting
const rateLimiter = require("./rate_limiter");

exports.checkRateLimit = onCall({ maxInstances: 5 }, async (request) => {
  const { action } = request.data;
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

exports.getRateLimitStatus = onCall({ maxInstances: 5 }, async (request) => {
  const { action } = request.data;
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

// Combined 6-hourly maintenance: bundle + payment retry + listing expiry
const scheduledMaintenance = require("./scheduled_maintenance");
exports.scheduledMaintenance = scheduledMaintenance.scheduledMaintenance;
