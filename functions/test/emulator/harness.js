/**
 * Connects a test file to the emulators that run.js started, using this
 * repository's rules. Each file has its own made-up "demo-" project, so files
 * do not affect each other and can never reach a real project. Razorpay is
 * replaced by a fake that keeps payments in memory.
 */
const crypto = require("crypto");
const fs = require("fs");
const path = require("path");

const PORT = Number(process.env.EMULATOR_PORT);
let PROJECT;
const ROOT = path.join(__dirname, "../../..");
const KEY_SECRET = "local-key-secret";
const HOOK_SECRET = "local-hook-secret";

const b64 = (value) => Buffer.from(JSON.stringify(value)).toString("base64url");

/** An unsigned token. Only emulators accept these. */
function token(uid, claims = {}) {
  const now = Math.floor(Date.now() / 1000);
  return `${b64({ alg: "none", type: "JWT" })}.${b64({
    iss: `https://securetoken.google.com/${PROJECT}`, aud: PROJECT, sub: uid, user_id: uid,
    iat: now, exp: now + 3600, auth_time: now,
    firebase: { sign_in_provider: "phone", identities: {} }, ...claims,
  })}.`;
}

function encode(v) {
  if (v === null) return { nullValue: null };
  if (v instanceof Date) return { timestampValue: v.toISOString() };
  if (Array.isArray(v)) return { arrayValue: { values: v.map(encode) } };
  if (typeof v === "object") return { mapValue: { fields: encodeAll(v) } };
  if (typeof v === "boolean") return { booleanValue: v };
  if (typeof v === "number") {
    return Number.isInteger(v) ? { integerValue: String(v) } : { doubleValue: v };
  }
  return { stringValue: v };
}
const encodeAll = (o) => Object.fromEntries(Object.entries(o).map(([k, v]) => [k, encode(v)]));

/** Sent only when awaited, so a list of checks runs one after another. */
const lazy = (run) => (...args) => ({ then: (ok, fail) => run(...args).then(ok, fail) });

/** Acts as the app: requests go through the security rules. */
function client(port, uid, claims) {
  const base = `http://127.0.0.1:${port}/v1/projects/${PROJECT}/databases/(default)/documents`;
  const headers = { "content-type": "application/json" };
  if (uid) headers.authorization = `Bearer ${token(uid, claims)}`;
  const send = lazy(async (method, url, body) => {
    const res = await fetch(url, { method, headers, body: body && JSON.stringify(body) });
    await res.text();
    if (res.status === 200) return "allowed";
    if (res.status === 401 || res.status === 403) return "denied";
    return `http ${res.status}`;
  });
  const field = (name) => `updateMask.fieldPaths=${encodeURIComponent(name)}`;
  return {
    get: (doc) => send("GET", `${base}/${doc}`),
    set: (doc, data) => send("PATCH", `${base}/${doc}`, { fields: encodeAll(data) }),
    /** [remove] lists fields to delete. */
    update: (doc, data, remove = []) => send("PATCH",
      `${base}/${doc}?${[...Object.keys(data), ...remove].map(field).join("&")}` +
      "&currentDocument.exists=true", { fields: encodeAll(data) }),
    remove: (doc) => send("DELETE", `${base}/${doc}`),
    query: (collection, filters) => send("POST", `${base}:runQuery`, { structuredQuery: {
      from: [{ collectionId: collection }],
      where: { compositeFilter: { op: "AND", filters: Object.entries(filters).map(([k, v]) => ({
        fieldFilter: { field: { fieldPath: k }, op: "EQUAL", value: encode(v) } })) } },
    } }),
  };
}

/** Realtime Database, as the app. */
function chatClient(port, uid) {
  const send = lazy(async (method, at, body) => {
    const auth = uid ? `&auth=${token(uid)}` : "";
    const res = await fetch(`http://127.0.0.1:${port}/${at}.json?ns=${PROJECT}${auth}`,
      { method, body: body === undefined ? undefined : JSON.stringify(body) });
    await res.text();
    if (res.status === 200) return "allowed";
    return res.status === 401 || res.status === 403 ? "denied" : `http ${res.status}`;
  });
  return {
    get: (at) => send("GET", at),
    set: (at, value) => send("PUT", at, value),
    update: (at, value) => send("PATCH", at, value),
    remove: (at) => send("DELETE", at),
  };
}

/** Razorpay with payments held in memory. */
function fakeRazorpay() {
  const state = { orders: {}, payments: {}, down: false };
  let n = 0;
  const check = () => {
    if (state.down) throw new Error("Razorpay is unreachable");
  };
  class Razorpay {
    constructor() {
      this.orders = {
        create: async (options) => {
          check();
          const order = { id: `order_${++n}`, ...options };
          state.orders[order.id] = order;
          return order;
        },
        fetchPayments: async (id) => {
          check();
          const items = Object.values(state.payments).filter((p) => p.order_id === id);
          return { count: items.length, items };
        },
      };
      this.payments = {
        fetch: async (id) => {
          check();
          if (!state.payments[id]) throw new Error("No such payment");
          return { ...state.payments[id] };
        },
        capture: async (id) => {
          check();
          state.payments[id].status = "captured";
          return { ...state.payments[id] };
        },
      };
    }
  }
  /** The customer pays in Checkout. */
  state.pay = (orderId, changes = {}) => {
    const id = `pay_${++n}`;
    state.payments[id] = { id, order_id: orderId, amount: state.orders[orderId].amount,
      currency: "INR", status: "captured", amount_refunded: 0, ...changes };
    return state.payments[id];
  };
  return { Razorpay, state };
}

async function start(name) {
  if (!PORT) throw new Error("Run these with: npm run test:emulator");
  PROJECT = `demo-${name}`;
  const port = PORT;
  const dbPort = PORT + 1;

  const rules = fs.readFileSync(path.join(ROOT, "firestore.rules"), "utf8");
  const loaded = await fetch(
    `http://127.0.0.1:${port}/emulator/v1/projects/${PROJECT}:securityRules`,
    { method: "PUT", body: JSON.stringify({ rules: { files: [{ name: "r", content: rules }] } }) });
  if (!loaded.ok) throw new Error(`Firestore rules: ${await loaded.text()}`);
  const chatRules = await fetch(
    `http://127.0.0.1:${dbPort}/.settings/rules.json?ns=${PROJECT}`,
    { method: "PUT", headers: { authorization: "Bearer owner" },
      body: fs.readFileSync(path.join(ROOT, "database.rules.json"), "utf8") });
  if (!chatRules.ok) throw new Error(`Database rules: ${await chatRules.text()}`);

  Object.assign(process.env, {
    GCLOUD_PROJECT: PROJECT,
    FIRESTORE_EMULATOR_HOST: `127.0.0.1:${port}`,
    FIREBASE_DATABASE_EMULATOR_HOST: `127.0.0.1:${dbPort}`,
    RAZORPAY_KEY_ID: "local",
    APP_SECRETS: JSON.stringify({ RAZORPAY_KEY_SECRET: KEY_SECRET,
      RAZORPAY_WEBHOOK_SECRET: HOOK_SECRET, FREE_LISTING_PHONE_KEY: "local-phone-key" }),
  });
  const razorpay = fakeRazorpay();
  const at = require.resolve("razorpay");
  require.cache[at] = { id: at, filename: at, loaded: true, exports: razorpay.Razorpay };
  const logger = require("firebase-functions/logger");
  for (const level of ["debug", "info", "log", "warn", "error"]) logger[level] = () => {};
  const admin = require("firebase-admin");
  admin.initializeApp({ projectId: PROJECT,
    databaseURL: `http://127.0.0.1:${dbPort}/?ns=${PROJECT}` });
  return {
    admin, db: admin.firestore(), rtdb: admin.database(), razorpay: razorpay.state,
    as: (uid, claims) => client(port, uid, claims),
    chatAs: (uid) => chatClient(dbPort, uid),
    async stop() {
      await admin.app().delete();
    },
  };
}

/** Calls an action, or a whole callable function. Returns its error code instead of throwing. */
async function call(fn, uid, data, claims = {}) {
  try {
    return await (fn.run ? fn.run.bind(fn) : fn)({ auth: uid ? { uid, token: { uid, ...claims } } : undefined, data });
  } catch (e) {
    return { error: e.code || "unknown", message: e.message };
  }
}

const sign = (secret, text) => crypto.createHmac("sha256", secret).update(text).digest("hex");
const checkoutSignature = (orderId, paymentId) => sign(KEY_SECRET, `${orderId}|${paymentId}`);

/** Delivers a webhook. [raw] keeps the exact bytes, as Razorpay sends them. */
function webhook(fn, body, { raw = JSON.stringify(body), signature } = {}) {
  const headers = { "x-razorpay-signature": signature ?? sign(HOOK_SECRET, raw) };
  return new Promise((resolve, reject) => {
    const res = {
      code: 200,
      status(code) {
        this.code = code;
        return this;
      },
      send() {
        resolve(this.code);
      },
      json() {
        resolve(this.code);
      },
      end() {
        resolve(this.code);
      },
      setHeader() {}, getHeader() {}, on() {
        return this;
      },
    };
    const req = { method: "POST", headers, body: JSON.parse(raw), rawBody: Buffer.from(raw),
      header: (k) => headers[k], get: (k) => headers[k], on() {} };
    Promise.resolve(fn(req, res)).catch(reject);
  });
}

const captured = (payment, event = "payment.captured") =>
  ({ event, created_at: 1, payload: { payment: { entity: payment } } });

module.exports = { start, call, webhook, captured, checkoutSignature };
