const admin = require("firebase-admin");
const logger = require("firebase-functions/logger");
const { onCall } = require("firebase-functions/v2/https");

const db = admin.firestore();

/**
 * Resolve default storage bucket name.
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
 * Build and upload homepage Firestore bundle to GCS.
 * @param {object} [meta]
 * @return {Promise<object>}
 */
async function generateHomepageBundleNow(meta = {}) {
  const bundleId = meta.bundleId || `homepage_${Date.now()}`;
  const bucket = admin.storage().bucket(getBucketName());
  const bundle = db.bundle(bundleId);

  const roomsQuery = db.collection("listings")
    .where("type", "==", "room")
    .where("visibility", "==", true)
    .orderBy("createdAt", "desc")
    .limit(20);

  const hostelsQuery = db.collection("listings")
    .where("type", "==", "hostel")
    .where("visibility", "==", true)
    .orderBy("createdAt", "desc")
    .limit(20);

  const servicesQuery = db.collection("listings")
    .where("type", "==", "service")
    .where("visibility", "==", true)
    .orderBy("createdAt", "desc")
    .limit(20);

  const flatmatesQuery = db.collection("listings")
    .where("type", "==", "flatmate")
    .where("visibility", "==", true)
    .orderBy("createdAt", "desc")
    .limit(20);

  const [roomsSnapshot, hostelsSnapshot, servicesSnapshot, flatmatesSnapshot] =
    await Promise.all([
      roomsQuery.get(),
      hostelsQuery.get(),
      servicesQuery.get(),
      flatmatesQuery.get(),
    ]);

  bundle.add("latest_rooms", roomsSnapshot);
  bundle.add("latest_hostels", hostelsSnapshot);
  bundle.add("latest_services", servicesSnapshot);
  bundle.add("latest_flatmates", flatmatesSnapshot);

  const bundleBuffer = bundle.build();
  const fileName = "bundles/homepage_bundle.json";
  const file = bucket.file(fileName);

  const totalDocuments =
    roomsSnapshot.size +
    hostelsSnapshot.size +
    servicesSnapshot.size +
    flatmatesSnapshot.size;

  await file.save(bundleBuffer, {
    metadata: {
      contentType: "application/json",
      cacheControl: "public, max-age=21600", // 6 hours
      metadata: {
        bundleId,
        generatedAt: new Date().toISOString(),
        roomsCount: String(roomsSnapshot.size),
        hostelsCount: String(hostelsSnapshot.size),
        servicesCount: String(servicesSnapshot.size),
        flatmatesCount: String(flatmatesSnapshot.size),
        totalDocuments: String(totalDocuments),
        ...(meta.triggeredBy ? { triggeredBy: meta.triggeredBy } : {}),
      },
    },
  });

  await file.makePublic();
  const publicUrl = `https://storage.googleapis.com/${bucket.name}/${fileName}`;

  logger.info(`Bundle generated successfully: ${bundleId}`, { publicUrl, totalDocuments });

  return {
    success: true,
    bundleId,
    url: publicUrl,
    totalDocuments,
  };
}

/**
 * Manual trigger for bundle generation (auth required).
 */
exports.generateBundleManual = onCall({ maxInstances: 1 }, async (request) => {
  if (!request.auth) {
    throw new Error("Authentication required");
  }

  logger.info("Manual bundle generation triggered by", request.auth.uid);
  try {
    return await generateHomepageBundleNow({
      bundleId: `homepage_manual_${Date.now()}`,
      triggeredBy: request.auth.uid,
    });
  } catch (error) {
    logger.error("Manual bundle generation failed:", error);
    throw error;
  }
});

exports.generateHomepageBundleNow = generateHomepageBundleNow;
