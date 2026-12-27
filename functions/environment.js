/**
 * The Firebase project this code runs in. There is no default project on
 * purpose: a wrong guess would read or write another environment's data.
 * @param {object} env
 * @return {{projectId: string, databaseURL: string, storageBucket: string}}
 */
function readEnvironment(env = process.env) {
  const config = JSON.parse(env.FIREBASE_CONFIG || "{}");
  const projectId = config.projectId || env.GCLOUD_PROJECT;
  if (!projectId) throw new Error("Cannot tell which Firebase project this is.");
  return {
    projectId,
    databaseURL: env.FIREBASE_DATABASE_URL || config.databaseURL ||
      `https://${projectId}-default-rtdb.firebaseio.com`,
    storageBucket: env.GCLOUD_STORAGE_BUCKET || config.storageBucket ||
      `${projectId}.firebasestorage.app`,
  };
}

module.exports = { readEnvironment };
