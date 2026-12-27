const test = require("node:test");
const assert = require("node:assert");
const fs = require("node:fs");
const path = require("node:path");
const { readEnvironment } = require("../environment");
const { checkDeploy, startedHere } = require("../../scripts/deploy");

const config = (values) => ({ FIREBASE_CONFIG: JSON.stringify(values) });

test("settings come from the project the code runs in", () => {
  const env = readEnvironment(config({
    projectId: "p1", databaseURL: "https://p1.example", storageBucket: "p1.bucket",
  }));
  assert.deepStrictEqual(env, {
    projectId: "p1", databaseURL: "https://p1.example", storageBucket: "p1.bucket",
  });
});

test("missing values are derived from the same project", () => {
  assert.deepStrictEqual(readEnvironment({ GCLOUD_PROJECT: "p2" }), {
    projectId: "p2",
    databaseURL: "https://p2-default-rtdb.firebaseio.com",
    storageBucket: "p2.firebasestorage.app",
  });
});

test("an unknown project fails instead of using a default one", () => {
  assert.throws(() => readEnvironment({}), /project/);
});

test("function code contains no project ID or Razorpay key", () => {
  const dir = path.join(__dirname, "..");
  for (const file of fs.readdirSync(dir).filter((f) => f.endsWith(".js"))) {
    const text = fs.readFileSync(path.join(dir, file), "utf8");
    assert.doesNotMatch(text, /application-livora|rzp_(test|live)_\w+|secretMasked/, file);
  }
});

const aliases = { staging: "s1", production: "p1" };
const good = { branch: "main", dirty: false, typed: "p1" };

test("production deploys need main, a clean tree and the typed project ID", () => {
  assert.strictEqual(checkDeploy("production", aliases, good), "p1");
  assert.throws(() => checkDeploy("production", aliases, { ...good, branch: "x" }), /main/);
  assert.throws(() => checkDeploy("production", aliases, { ...good, dirty: true }), /uncommitted/);
  assert.throws(() => checkDeploy("production", aliases, { ...good, typed: "s1" }), /match/);
});

test("other environments still need the typed project ID", () => {
  assert.strictEqual(checkDeploy("staging", aliases, { branch: "x", dirty: true, typed: "s1" }), "s1");
  assert.throws(() => checkDeploy("staging", aliases, { typed: "" }), /match/);
  assert.throws(() => checkDeploy("development", aliases, { typed: "d1" }), /not set up/);
  assert.throws(() => checkDeploy(undefined, aliases, { typed: "" }), /not set up/);
});

test("every deploy target rejects a plain firebase deploy", () => {
  const firebase = require("../../firebase.json");
  for (const target of [firebase.firestore, firebase.storage, firebase.database, ...firebase.functions]) {
    assert.deepStrictEqual(target.predeploy, ["node scripts/deploy.js --check"]);
  }
  assert.ok(!startedHere({ GCLOUD_PROJECT: "p1" }));
  assert.ok(!startedHere({}));
  assert.ok(!startedHere({ GCLOUD_PROJECT: "p1", LIVORA_DEPLOY: "s1" }));
  assert.ok(startedHere({ GCLOUD_PROJECT: "p1", LIVORA_DEPLOY: "p1" }));
});
