const { onSchedule } = require("firebase-functions/v2/scheduler");
const { onCall } = require("firebase-functions/v2/https");
const admin = require("firebase-admin");
const logger = require("firebase-functions/logger");
const { GoogleAuth } = require("google-auth-library");

const rtdb = admin.database();

const RETENTION_MONTHS = 1; // Keep current month + previous calendar month window via partition string

/**
 * Resolve the default Firebase / GCS bucket name.
 * @return {string}
 */
function getBucketName() {
  if (process.env.GCLOUD_STORAGE_BUCKET) {
    return process.env.GCLOUD_STORAGE_BUCKET;
  }
  if (process.env.FIREBASE_CONFIG) {
    try {
      const cfg = JSON.parse(process.env.FIREBASE_CONFIG);
      if (cfg.storageBucket) return cfg.storageBucket;
    } catch (_) {
      // ignore
    }
  }
  return "application-livora.appspot.com";
}

/**
 * Archive chat partition to Cloud Storage before deletion.
 * @param {string} chatRoomId
 * @param {string} partition
 * @param {object} partitionData
 * @return {Promise<string>}
 */
async function archivePartition(chatRoomId, partition, partitionData) {
  const bucket = admin.storage().bucket(getBucketName());

  const archiveData = {
    chatRoomId,
    partition,
    archivedAt: new Date().toISOString(),
    messageCount: Object.keys(partitionData || {}).length,
    messages: partitionData,
    retentionMonths: RETENTION_MONTHS,
  };

  const fileName = `chat_archives/${chatRoomId}/${partition}.json`;
  const file = bucket.file(fileName);

  await file.save(JSON.stringify(archiveData), {
    metadata: {
      contentType: "application/json",
      metadata: {
        chatRoomId,
        partition,
        archivedAt: new Date().toISOString(),
        messageCount: String(Object.keys(partitionData || {}).length),
      },
    },
    gzip: true,
  });

  const publicUrl = `gs://${bucket.name}/${fileName}`;
  logger.info(`Archived partition ${chatRoomId}/${partition} to ${publicUrl}`);
  return publicUrl;
}

/**
 * Cutoff partition key YYYY_MM — partitions strictly older than this are purged.
 * Keeps roughly the last calendar month of completed partitions plus current.
 * @return {string}
 */
function getCutoffPartition() {
  const cutoff = new Date();
  cutoff.setUTCMonth(cutoff.getUTCMonth() - RETENTION_MONTHS);
  const y = cutoff.getUTCFullYear();
  const m = String(cutoff.getUTCMonth() + 1).padStart(2, "0");
  return `${y}_${m}`;
}

/**
 * Fetch chat room IDs using shallow REST with Google Auth (CF v2 friendly).
 * @return {Promise<string[]>}
 */
async function getChatRoomIds() {
  const dbUrl =
    admin.app().options.databaseURL ||
    `https://${process.env.GCLOUD_PROJECT || process.env.GCP_PROJECT || "application-livora"}-default-rtdb.firebaseio.com`;

  try {
    const auth = new GoogleAuth({
      scopes: ["https://www.googleapis.com/auth/firebase.database", "https://www.googleapis.com/auth/userinfo.email"],
    });
    const client = await auth.getClient();
    const tokenResponse = await client.getAccessToken();
    const token = tokenResponse && tokenResponse.token ? tokenResponse.token : tokenResponse;

    if (token) {
      const response = await fetch(`${dbUrl}/chat_rooms.json?shallow=true`, {
        headers: { Authorization: `Bearer ${token}` },
      });
      if (response.ok) {
        const data = await response.json();
        return data ? Object.keys(data) : [];
      }
      logger.warn("Shallow REST non-OK", { status: response.status });
    }
  } catch (error) {
    logger.warn("Shallow REST fetch failed, using limited SDK fallback:", error.message);
  }

  // Fallback: only safe for small DBs — use shallow-like limit via orderByKey if possible
  const snapshot = await rtdb.ref("chat_rooms").limitToFirst(500).once("value");
  if (!snapshot.exists()) return [];
  return Object.keys(snapshot.val());
}

/**
 * Run chat partition cleanup.
 * @return {Promise<object>}
 */
async function runChatCleanup() {
  const cutoffPartition = getCutoffPartition();
  logger.info(`Starting chat cleanup. Deleting partitions older than ${cutoffPartition} (retention ~${RETENTION_MONTHS} month)`);

  const roomIds = await getChatRoomIds();
  if (roomIds.length === 0) {
    logger.info("No chat rooms found");
    return {
      success: true,
      archivedPartitions: 0,
      deletedPartitions: 0,
      skippedPartitions: 0,
      cutoffPartition,
      retentionMonths: RETENTION_MONTHS,
      roomsScanned: 0,
    };
  }

  logger.info(`Found ${roomIds.length} chat rooms to inspect`);

  let deletedCount = 0;
  let archivedCount = 0;
  let skippedCount = 0;

  // Serialize rooms for accurate metrics and lower memory pressure
  for (const roomId of roomIds) {
    try {
      const messagesSnap = await rtdb.ref(`chat_rooms/${roomId}/messages`).once("value");
      if (!messagesSnap.exists()) continue;

      const partitions = messagesSnap.val();
      for (const partition of Object.keys(partitions)) {
        if (!/^\d{4}_\d{2}$/.test(partition)) continue;
        if (!(partition < cutoffPartition)) continue;

        const partitionData = partitions[partition];
        try {
          if (partitionData) {
            await archivePartition(roomId, partition, partitionData);
            archivedCount += 1;
          }
          await rtdb.ref(`chat_rooms/${roomId}/messages/${partition}`).remove();
          deletedCount += 1;
          logger.info(`Deleted partition ${roomId}/${partition}`);
        } catch (partErr) {
          skippedCount += 1;
          logger.error(`Skip partition ${roomId}/${partition}`, partErr);
          // Do not delete if archive failed
        }
      }
    } catch (err) {
      logger.error(`Failed to process room ${roomId}`, err);
    }
  }

  const result = {
    success: true,
    archivedPartitions: archivedCount,
    deletedPartitions: deletedCount,
    skippedPartitions: skippedCount,
    cutoffPartition,
    retentionMonths: RETENTION_MONTHS,
    roomsScanned: roomIds.length,
  };
  logger.info("Chat cleanup complete", result);
  return result;
}

/**
 * Monthly scheduled cleanup.
 */
exports.cleanupOldChatPartitions = onSchedule({
  schedule: "0 3 1 * *",
  timeZone: "Asia/Kolkata",
  maxInstances: 1,
}, async () => {
  return runChatCleanup();
});

/**
 * Manual callable for ops/testing (admin only).
 */
exports.cleanupChatPartitionsManual = onCall({ maxInstances: 1 }, async (request) => {
  if (!request.auth) {
    throw new Error("Authentication required");
  }
  const db = admin.firestore();
  const userDoc = await db.collection("users").doc(request.auth.uid).get();
  if (!userDoc.exists || userDoc.data().accountStatus !== "admin") {
    throw new Error("Admin only");
  }
  return runChatCleanup();
});

exports.runChatCleanup = runChatCleanup;
