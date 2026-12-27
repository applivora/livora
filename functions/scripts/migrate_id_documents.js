/**
 * One-off: move users/{uid}.idDocumentUrl into users/{uid}/private/verification.
 * Badges are not touched.
 *
 * Dry run (default):  node scripts/migrate_id_documents.js
 * Apply:              node scripts/migrate_id_documents.js --apply
 *
 * Needs GCLOUD_PROJECT and GOOGLE_APPLICATION_CREDENTIALS for the project.
 */
const admin = require("firebase-admin");

const projectId = process.env.GCLOUD_PROJECT;
if (!projectId) throw new Error("Set GCLOUD_PROJECT to the project to migrate.");
admin.initializeApp({ projectId });

(async () => {
  const apply = process.argv.includes("--apply");
  const db = admin.firestore();
  const users = await db.collection("users").get();
  const found = users.docs.filter((d) => d.get("idDocumentUrl"));
  console.log(`${found.length} of ${users.size} users have a public ID document link.`);

  for (const doc of found) {
    console.log(`${apply ? "Moving" : "Would move"}: ${doc.id}`);
    if (!apply) continue;
    const batch = db.batch();
    batch.set(doc.ref.collection("private").doc("verification"), {
      idType: doc.get("idType") || null,
      documentUrl: doc.get("idDocumentUrl"),
    }, { merge: true });
    batch.update(doc.ref, { idDocumentUrl: admin.firestore.FieldValue.delete() });
    await batch.commit();
  }
  if (!apply) console.log("Dry run only. Re-run with --apply to make changes.");
})().catch((e) => {
  console.error(e);
  process.exit(1);
});
