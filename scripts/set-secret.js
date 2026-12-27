#!/usr/bin/env node
/**
 * Changes one value inside the single APP_SECRETS entry (functions/secrets.js).
 *
 *   node scripts/set-secret.js staging RAZORPAY_KEY_SECRET
 *
 * Paste the value when asked. Then deploy the functions, because they keep
 * using the version they were deployed with, and only then remove the old one:
 *   firebase functions:secrets:prune --project <project id>
 * Never replace FREE_LISTING_PHONE_KEY: every number could claim again.
 */
const { execSync } = require("node:child_process");
const fs = require("node:fs");
const path = require("node:path");
const readline = require("node:readline/promises");

const NAMES = ["RAZORPAY_KEY_SECRET", "RAZORPAY_WEBHOOK_SECRET", "FREE_LISTING_PHONE_KEY", "BREVO_API_KEY"];

/** The new JSON. Refuses anything that would lose or damage a value. */
function withValue(saved, name, value) {
  if (!NAMES.includes(name)) throw new Error(`Use one of: ${NAMES.join(", ")}`);
  const text = String(value ?? "").trim();
  if (!text || /\s/.test(text)) throw new Error("The value is empty or has spaces.");
  if (name === "FREE_LISTING_PHONE_KEY" && saved[name] && saved[name] !== text) {
    throw new Error("The phone key must not change.");
  }
  return { ...saved, [name]: text };
}

async function main([environment, name]) {
  const { projects } = JSON.parse(fs.readFileSync(path.join(__dirname, "../.firebaserc"), "utf8"));
  if (!Object.hasOwn(projects, environment ?? "")) throw new Error("Say which environment, for example: staging");
  if (!NAMES.includes(name)) throw new Error(`Use one of: ${NAMES.join(", ")}`);
  const project = projects[environment];
  const gcloud = (args, input) => execSync(`gcloud secrets ${args} --project ${project}`,
    { input, encoding: "utf8", stdio: ["pipe", "pipe", "pipe"] });

  const exists = gcloud('list --format="value(name)"').split(/\s+/).includes("APP_SECRETS");
  const saved = exists ? JSON.parse(gcloud("versions access latest --secret APP_SECRETS")) : {};
  const prompt = readline.createInterface({ input: process.stdin, output: process.stderr });
  const value = await prompt.question(`New ${name} for ${project}: `);
  prompt.close();
  const next = JSON.stringify(withValue(saved, name, value));
  if (exists) gcloud("versions add APP_SECRETS --data-file=-", next);
  else gcloud("create APP_SECRETS --replication-policy=automatic --data-file=-", next);
  console.log(`Saved. APP_SECRETS now holds: ${Object.keys(JSON.parse(next)).join(", ")}. Deploy the functions next.`);
}

module.exports = { withValue };
if (require.main === module) {
  main(process.argv.slice(2)).catch((e) => {
    console.error(e.message);
    process.exit(2);
  });
}
