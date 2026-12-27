/**
 * Payments through Razorpay.
 *
 * An order is applied in one transaction, only after Razorpay says the money
 * was captured. The app callback, the webhook and the recovery job all end in
 * applyPayment, so whichever comes first wins and the rest change nothing.
 */
const crypto = require("crypto");
const admin = require("firebase-admin");
const Razorpay = require("razorpay");
const {onCall, HttpsError, onRequest} = require("firebase-functions/v2/https");
const {defineSecret, defineString} = require("firebase-functions/params");
const logger = require("firebase-functions/logger");
const {FieldValue, Timestamp} = require("firebase-admin/firestore");
const {requireActiveUser} = require("./accounts");
const {findPlan, priceInPaise} = require("./plans");
const {DAY_MS, addDays, activation} = require("./listing_state");

const db = admin.firestore();

const KEY_ID = defineString("RAZORPAY_KEY_ID"); // Public, so not a secret
const KEY_SECRET = defineSecret("RAZORPAY_KEY_SECRET");
const WEBHOOK_SECRET = defineSecret("RAZORPAY_WEBHOOK_SECRET");

const FIRST_CHECK_MS = 10 * 60 * 1000;
const GIVE_UP_MS = 7 * DAY_MS;

/** Money went back, so nothing may be given for these orders again. */
const REVERSED = ["refunded", "charged_back"];

function razorpay() {
  const id = KEY_ID.value();
  const secret = KEY_SECRET.value();
  if (!id || !secret) throw new Error("The Razorpay keys are not set");
  return new Razorpay({key_id: id, key_secret: secret});
}

function sameSignature(secret, content, received) {
  const expected = crypto.createHmac("sha256", secret).update(content).digest();
  const given = Buffer.from(String(received || ""), "hex");
  return given.length === expected.length && crypto.timingSafeEqual(given, expected);
}

/** Razorpay's errors are plain objects, not Error. */
const reasonOf = (e) => e.message || (e.error && e.error.description) || String(e);

async function orderWhere(field, value) {
  if (!value) return null;
  const found = await db.collection("payment_orders").where(field, "==", value).limit(1).get();
  return found.empty ? null : found.docs[0];
}

// ---- applying a payment ----

/** Money was taken but nothing can be given for it. A person must decide. */
function needsPerson(tx, ref, changes, reason) {
  logger.error("Payment needs review", {order: ref.id, reason});
  tx.update(ref, {...changes, needsReview: true, reviewReason: reason,
    nextCheckAt: FieldValue.delete()});
  return "review";
}

/**
 * Safe to call any number of times, at the same time.
 * @param {object} ref payment_orders document
 * @param {object} payment as reported by Razorpay
 * @param {string} source where the news came from
 * @return {Promise<string>} completed, review, refunded or pending
 */
async function applyPayment(ref, payment, source) {
  return db.runTransaction(async (tx) => {
    const order = (await tx.get(ref)).data();
    if (REVERSED.includes(order.status)) return "refunded";
    if (order.status === "completed") {
      if (order.razorpayPaymentId && order.razorpayPaymentId !== payment.id) {
        tx.update(ref, {needsReview: true, reviewReason: "paid_twice",
          extraPaymentIds: FieldValue.arrayUnion(payment.id)});
      }
      return "completed";
    }
    if (payment.status !== "captured") return "pending";

    const paid = {status: "paid", razorpayPaymentId: payment.id, paidVia: source,
      paidAt: FieldValue.serverTimestamp()};
    if (payment.order_id !== order.razorpayOrderId || payment.currency !== order.currency ||
        Number(payment.amount) !== order.amount) {
      return needsPerson(tx, ref, paid, "amount_mismatch");
    }
    const plan = findPlan(order.type, order.planId);
    if (!plan) return needsPerson(tx, ref, paid, "unknown_plan");
    const days = order.days || plan.days;
    const done = (period) => tx.update(ref, {...paid, status: "completed",
      fulfillmentStatus: "completed", fulfilledAt: FieldValue.serverTimestamp(),
      entitlement: period, nextCheckAt: FieldValue.delete(), lastError: FieldValue.delete()});

    const user = db.collection("users").doc(order.userId);
    const profile = await tx.get(user);
    if (!profile.exists) return needsPerson(tx, ref, paid, "account_missing");
    if (profile.get("accountStatus") === "suspended") {
      return needsPerson(tx, ref, paid, "account_suspended");
    }
    if (order.type === "subscription") {
      const same = await tx.get(user.collection("subscriptions")
          .where("planId", "==", order.planId));
      const latest = same.docs.filter((d) => d.get("status") === "active")
          .map((d) => d.get("expiresAt")).filter((end) => end && end.toMillis)
          .sort((a, b) => b.toMillis() - a.toMillis())[0];
      const period = addDays(latest, days);
      // The order's own ID, so one order can never make two subscriptions
      tx.create(user.collection("subscriptions").doc(ref.id), {
        planId: order.planId, planName: plan.name, status: "active", store: "razorpay",
        startAt: period.from, expiresAt: period.until, purchasedAt: Timestamp.now(),
        createdAt: Timestamp.now(), paymentOrderId: ref.id, autoRenew: false,
      });
      done(period);
      return "completed";
    }

    const listingRef = db.collection("listings").doc(order.listingId);
    const listing = (await tx.get(listingRef)).data();
    if (!listing) return needsPerson(tx, ref, paid, "listing_missing");
    if (listing.userId !== order.userId) return needsPerson(tx, ref, paid, "listing_owner");
    if (listing.type !== order.type) return needsPerson(tx, ref, paid, "listing_type");
    if (listing.hidden === true) return needsPerson(tx, ref, paid, "listing_hidden");
    const {period, fields} = activation(listing,
        {days, planId: order.planId, paymentStatus: "completed", orderId: ref.id});
    tx.update(listingRef, fields);
    done(period);
    return "completed";
  });
}

/** Applies a payment, and leaves a trace for the recovery job if that fails. */
async function settle(ref, paymentOrFetch, source) {
  try {
    let payment = typeof paymentOrFetch === "function" ? await paymentOrFetch() : paymentOrFetch;
    if (payment.status === "authorized") {
      const client = razorpay();
      try {
        payment = await client.payments.capture(payment.id, payment.amount, payment.currency);
      } catch (_) {
        payment = await client.payments.fetch(payment.id); // Captured meanwhile
      }
    }
    return await applyPayment(ref, payment, source);
  } catch (e) {
    await noteFailure(ref, reasonOf(e));
    throw e;
  }
}

async function noteFailure(ref, reason) {
  logger.error("Payment not applied yet", {order: ref.id, reason});
  try {
    await db.runTransaction(async (tx) => {
      const order = (await tx.get(ref)).data();
      if (["completed", ...REVERSED].includes(order.status)) return;
      tx.update(ref, {fulfillmentStatus: "failed", lastError: reason,
        fulfillmentAttempts: FieldValue.increment(1),
        nextCheckAt: Timestamp.fromMillis(Date.now() + 60 * 1000)});
    });
  } catch (e) {
    logger.error("Could not record the failure", {order: ref.id, reason: reasonOf(e)});
  }
}

/** Takes back the unused part of what an order gave. */
async function reverse(ref, status) {
  await db.runTransaction(async (tx) => {
    const order = (await tx.get(ref)).data();
    if (REVERSED.includes(order.status)) return;
    const close = () => tx.update(ref, {status, nextCheckAt: FieldValue.delete(),
      reversedAt: FieldValue.serverTimestamp()});
    const period = order.entitlement;
    const now = Date.now();
    const unused = period ?
      period.until.toMillis() - Math.max(now, period.from.toMillis()) : 0;
    if (unused <= 0) return close();

    if (order.type === "subscription") {
      const sub = db.doc(`users/${order.userId}/subscriptions/${ref.id}`);
      if ((await tx.get(sub)).exists) {
        tx.update(sub, {status: "cancelled", cancelledAt: FieldValue.serverTimestamp()});
      }
      return close();
    }
    const listingRef = db.collection("listings").doc(order.listingId);
    const listing = (await tx.get(listingRef)).data();
    if (listing && listing.expiryDate && listing.expiryDate.toMillis) {
      const end = listing.expiryDate.toMillis() - unused;
      // A second of slack: both times were computed moments apart
      tx.update(listingRef, end > now + 1000 ? {expiryDate: Timestamp.fromMillis(end)} : {
        expiryDate: Timestamp.fromMillis(end), visibility: false, status: "expired",
        paymentStatus: status, expiredAt: FieldValue.serverTimestamp()});
    }
    close();
  });
}

// ---- called by the app ----

exports.createPaymentOrder = onCall({maxInstances: 10, secrets: [KEY_SECRET]},
    async (request) => {
      const userId = await requireActiveUser(request);
      const {planId, listingId, type} = request.data || {};
      const plan = findPlan(type, planId);
      if (!plan) throw new HttpsError("invalid-argument", "This plan is not available.");

      const forListing = type !== "subscription";
      if (forListing) {
        if (typeof listingId !== "string" || !listingId || listingId.includes("/")) {
          throw new HttpsError("invalid-argument", "Choose a listing.");
        }
        const listing = (await db.collection("listings").doc(listingId).get()).data();
        if (!listing) throw new HttpsError("not-found", "This listing no longer exists.");
        if (listing.userId !== userId) {
          throw new HttpsError("permission-denied", "This is not your listing.");
        }
        if (listing.type !== type) {
          throw new HttpsError("invalid-argument", "This plan is for another kind of listing.");
        }
        if (listing.hidden === true) {
          throw new HttpsError("failed-precondition", "This listing was hidden by our team.");
        }
      }

      const price = await db.doc(plan.pricePath).get();
      const amount = priceInPaise(price.exists ? price.data() : null, plan.fallback);
      if (!amount) throw new HttpsError("failed-precondition", "This plan has no price yet.");

      const ref = db.collection("payment_orders").doc();
      const currency = "INR";
      let razorpayOrder;
      try {
        razorpayOrder = await razorpay().orders.create({amount, currency, receipt: ref.id,
          notes: {orderDocId: ref.id, type, planId}});
      } catch (e) {
        logger.error("Could not create a Razorpay order", {reason: reasonOf(e)});
        throw new HttpsError("internal", "Could not start the payment. Try again.");
      }
      // Saved before the app learns the order ID, so nobody can pay an unknown order
      await ref.create({
        userId, type, planId, listingId: forListing ? listingId : null, days: plan.days,
        amount, currency, status: "pending", fulfillmentStatus: "not_started",
        fulfillmentAttempts: 0, razorpayOrderId: razorpayOrder.id,
        createdAt: FieldValue.serverTimestamp(),
        nextCheckAt: Timestamp.fromMillis(Date.now() + FIRST_CHECK_MS),
        metadata: {planName: plan.name},
      });
      if (forListing) await markPending(listingId);
      return {orderDocId: ref.id, orderId: razorpayOrder.id, amount, currency,
        keyId: KEY_ID.value()};
    });

/** Only a listing that has never been live moves to payment_pending. */
async function markPending(listingId) {
  const ref = db.collection("listings").doc(listingId);
  await db.runTransaction(async (tx) => {
    const listing = (await tx.get(ref)).data();
    if (listing && !listing.activatedAt && listing.visibility !== true) {
      tx.update(ref, {status: "payment_pending"});
    }
  });
}

/** Speeds up activation. The payment itself is checked with Razorpay. */
exports.verifyPaymentSignature = onCall({maxInstances: 10, secrets: [KEY_SECRET]},
    async (request) => {
      const uid = request.auth && request.auth.uid;
      if (!uid) throw new HttpsError("unauthenticated", "Sign in first.");
      const {orderId, paymentId, signature} = request.data || {};
      if (![orderId, paymentId, signature].every((v) => typeof v === "string" && v)) {
        throw new HttpsError("invalid-argument", "Missing payment details.");
      }
      if (!sameSignature(KEY_SECRET.value(), `${orderId}|${paymentId}`, signature)) {
        throw new HttpsError("permission-denied", "This payment could not be confirmed.");
      }
      const order = await orderWhere("razorpayOrderId", orderId);
      if (!order) throw new HttpsError("not-found", "This order does not exist.");
      if (order.get("userId") !== uid) {
        throw new HttpsError("permission-denied", "This is not your order.");
      }
      let status;
      try {
        const fetchPayment = () => razorpay().payments.fetch(paymentId);
        status = await settle(order.ref, fetchPayment, "app");
      } catch (_) {
        throw new HttpsError("unavailable", "Still confirming your payment.");
      }
      if (status === "review") {
        throw new HttpsError("failed-precondition", "Our team needs to check this payment.");
      }
      return {success: status === "completed", status};
    });

// ---- called by Razorpay ----

async function handleEvent(event) {
  const part = (name) => event.payload && event.payload[name] && event.payload[name].entity;
  const payment = part("payment");
  const related = part("refund") || part("dispute");
  const order = (payment && await orderWhere("razorpayOrderId", payment.order_id)) ||
    await orderWhere("razorpayPaymentId",
        (related && related.payment_id) || (payment && payment.id));
  if (!order) {
    // Trying again would not help, so this still counts as received
    logger.error("Webhook for an unknown order", {event: event.event});
    return;
  }
  switch (event.event) {
    case "payment.captured":
    case "order.paid":
      await settle(order.ref, payment, "webhook");
      break;
    case "payment.failed":
      await order.ref.update({lastPaymentError: payment.error_description || "failed"});
      break;
    case "refund.processed":
      await order.ref.update({amountRefunded: Number(payment.amount_refunded) || 0});
      if (payment.id === (order.get("razorpayPaymentId") || payment.id) &&
          Number(payment.amount_refunded) >= order.get("amount")) {
        await reverse(order.ref, "refunded");
      }
      break;
    case "payment.dispute.created":
      await order.ref.update({needsReview: true, reviewReason: "dispute"});
      break;
    case "payment.dispute.lost":
      await reverse(order.ref, "charged_back");
      break;
    case "payment.dispute.won":
      await order.ref.update({needsReview: false, reviewReason: "dispute_won"});
      break;
    default:
      logger.info("Webhook ignored", {event: event.event});
  }
}

const webhook = onRequest({secrets: [WEBHOOK_SECRET, KEY_SECRET]}, async (req, res) => {
  const secret = WEBHOOK_SECRET.value();
  if (!secret) {
    logger.error("RAZORPAY_WEBHOOK_SECRET is not set");
    return res.status(500).send("Not configured");
  }
  if (!req.rawBody || !sameSignature(secret, req.rawBody, req.headers["x-razorpay-signature"])) {
    logger.warn("Webhook with an invalid signature");
    return res.status(401).send("Invalid signature");
  }
  try {
    // Named after the signed bytes: the event ID header is not signed
    const seen = db.collection("webhook_events")
        .doc(crypto.createHash("sha256").update(req.rawBody).digest("hex"));
    if ((await seen.get()).exists) return res.json({status: "already processed"});
    await handleEvent(req.body);
    await seen.set({event: String(req.body.event), at: FieldValue.serverTimestamp()});
    res.json({status: "ok"});
  } catch (e) {
    logger.error("Webhook failed", {reason: reasonOf(e)});
    res.status(500).send("Try again"); // Razorpay sends it again later
  }
});
exports.handleRazorpayWebhookV2 = webhook;
exports.handleRazorpayWebhook = webhook; // The older address

// ---- recovery ----

/**
 * Asks Razorpay about every order that is due, so a lost callback or webhook
 * cannot lose a payment.
 * @return {Promise<{checked: number, fulfilled: number, failed: number}>}
 */
async function reconcilePaymentsNow() {
  const now = Date.now();
  const due = await db.collection("payment_orders")
      .where("nextCheckAt", "<=", Timestamp.fromMillis(now)).orderBy("nextCheckAt").limit(50).get();
  const result = {checked: due.size, fulfilled: 0, failed: 0};
  if (due.empty) return result;
  const client = razorpay();
  for (const doc of due.docs) {
    const age = now - doc.get("createdAt").toMillis();
    const later = Timestamp.fromMillis(now + Math.min(Math.max(age, FIRST_CHECK_MS), DAY_MS));
    try {
      const {items} = await client.orders.fetchPayments(doc.get("razorpayOrderId"));
      const payment = items.find((p) => p.status === "captured") ||
        items.find((p) => p.status === "authorized");
      const status = payment ? await settle(doc.ref, payment, "recovery") : "pending";
      if (status === "completed") {
        result.fulfilled++;
      } else if (status === "pending") {
        await stillUnpaid(doc.ref, age > GIVE_UP_MS, later);
      }
    } catch (e) {
      result.failed++;
      logger.error("Could not check an order", {order: doc.id, reason: reasonOf(e)});
      await doc.ref.update({nextCheckAt: later, lastError: reasonOf(e)});
    }
  }
  return result;
}

/** In a transaction, because a webhook may complete the order meanwhile. */
async function stillUnpaid(ref, giveUp, later) {
  await db.runTransaction(async (tx) => {
    const status = (await tx.get(ref)).get("status");
    if (["completed", ...REVERSED].includes(status)) return;
    tx.update(ref, giveUp ?
      {status: "abandoned", nextCheckAt: FieldValue.delete()} : {nextCheckAt: later});
  });
}
exports.reconcilePaymentsNow = reconcilePaymentsNow;
