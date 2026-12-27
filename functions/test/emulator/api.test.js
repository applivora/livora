const {test, before, after} = require("node:test");
const assert = require("node:assert/strict");
const {start, call} = require("./harness");

let env;
let index;
const api = (uid, name, data, claims) => call(index.api, uid, {name, data}, claims);

before(async () => {
  env = await start("api");
  // index.js starts the app itself
  await env.admin.app().delete();
  process.env.FIREBASE_CONFIG = JSON.stringify({projectId: process.env.GCLOUD_PROJECT,
    storageBucket: "demo.appspot.com",
    databaseURL: `http://127.0.0.1:${Number(process.env.EMULATOR_PORT) + 1}/?ns=demo-api`});
  index = require("../../index");
  env.db = env.admin.firestore();
  await Promise.all(["ann", "bob"].map((uid) =>
    env.db.doc(`users/${uid}`).set({username: uid, accountStatus: "active"})));
});
after(() => env.stop());

test("only three functions are deployed, and one of them on a schedule", () => {
  assert.deepEqual(Object.keys(index).sort(),
      ["api", "handleRazorpayWebhookV2", "scheduledMaintenance"]);
  const scheduled = Object.values(index).filter((f) => f.__endpoint.scheduleTrigger);
  assert.equal(scheduled.length, 1);
});

test("they share one secret", () => {
  for (const f of Object.values(index)) {
    assert.deepEqual(f.__endpoint.secretEnvironmentVariables, [{key: "APP_SECRETS"}]);
  }
});

test("the app's calls reach their action", async () => {
  assert.equal((await api("ann", "startChat", {otherUserId: "bob"})).isNew, true);
  assert.equal((await api("ann", "getFreeListingStatus", {})).needsPhone, true);
  assert.equal((await api("ann", "requestEmailOtp", {email: "a@b.co"})).error, "unavailable");
});

test("every action the app names exists", async () => {
  const fs = require("fs");
  const path = require("path");
  const lib = path.join(__dirname, "../../../lib");
  const names = new Set(fs.readdirSync(lib, {recursive: true}).filter((f) => f.endsWith(".dart"))
      .flatMap((f) => [...fs.readFileSync(path.join(lib, f), "utf8")
          .matchAll(/(?:callServer<[^(]*>\(|_act\(reportId,)\s*'(\w+)'/g)].map((m) => m[1])));
  assert.equal(names.size, 14);
  for (const name of names) {
    // Signed out, so an action that exists refuses for that reason
    assert.notEqual((await api(null, name, {})).message, "Unknown action.", name);
  }
});

test("unknown actions and strangers are refused", async () => {
  for (const name of ["nothing", "constructor", "__proto__", undefined, {}]) {
    assert.equal((await api("ann", name, {})).error, "invalid-argument");
  }
  assert.equal((await api(null, "startChat", {otherUserId: "bob"})).error, "unauthenticated");
  for (const name of ["moderateListing", "setUserSuspended"]) {
    assert.equal((await api("ann", name, {})).error, "permission-denied");
  }
  assert.ok((await api("ann", "getReports", {})).error);
});

test("five listings a day, even when sent together", async () => {
  const results = await Promise.all(Array.from({length: 7}, () =>
    api("ann", "checkRateLimit", {action: "listings"})));
  assert.equal(results.filter((r) => r.allowed).length, 5);
  assert.equal((await api("ann", "checkRateLimit", {action: "toString"})).error,
      "invalid-argument");
});

test("maintenance ends listings each time and tidies chats once a month", async () => {
  const {runMaintenance} = require("../../scheduled_maintenance");
  const listing = env.db.doc("listings/old");
  await listing.set({visibility: true, status: "active", expiryDate: new Date(Date.now() - 1000)});
  let runs = 0;
  const failing = async () => {
    runs++;
    throw new Error("storage is down");
  };
  await assert.rejects(runMaintenance({}, failing), /storage is down/);
  assert.equal((await listing.get()).get("status"), "expired");
  const working = async () => {
    runs++;
  };
  await runMaintenance({}, working); // Tried again after the failure
  await runMaintenance({}, working); // Already done this month
  assert.equal(runs, 2);
});
