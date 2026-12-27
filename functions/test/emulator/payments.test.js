const {test, before, after, beforeEach} = require("node:test");
const assert = require("node:assert/strict");
const {start, call, webhook, captured, checkoutSignature} = require("./harness");

let env; let db; let pay; let free;
let n = 0;
let listingId;
const DAY = 24 * 60 * 60 * 1000;
const phone = (number) => ({phone_number: number});

const draft = (userId, extra = {}) => ({
  userId, title: "Room", description: "Nice", type: "room", location: "Pune",
  rent: 9000, visibility: false, status: "draft", ...extra,
});
const listing = async (id = listingId) => (await db.doc(`listings/${id}`).get()).data();
const order = async (o) => (await db.doc(`payment_orders/${o.orderDocId}`).get()).data();
const subs = async (uid) => (await db.collection(`users/${uid}/subscriptions`).get()).docs;
const buy = (uid = "owner", data = {}) => call(pay.createPaymentOrder, uid,
    {planId: "7Day", type: "room", listingId, ...data});
const verify = (o, payment, uid = "owner") => call(pay.verifyPaymentSignature, uid, {
  orderId: o.orderId, paymentId: payment.id, signature: checkoutSignature(o.orderId, payment.id)});
const hook = (payment, event) => webhook(pay.handleRazorpayWebhookV2, captured(payment, event));
const daysLeft = (stamp) => Math.round((stamp.toMillis() - Date.now()) / DAY);
const member = async () => {
  const uid = `u${++n}`;
  await db.doc(`users/${uid}`).set({accountStatus: "active"});
  return uid;
};
const makeDue = (o) => db.doc(`payment_orders/${o.orderDocId}`)
    .update({nextCheckAt: new Date(Date.now() - 1000)});

before(async () => {
  env = await start("payments");
  db = env.db;
  pay = require("../../payment_service");
  free = require("../../free_listing");
  await db.doc("plan_prices/list_room/day_wise_prices/7 days").set({actual_price: 100});
  await db.doc("plan_prices/list_hostelpg/day_wise_prices/7 days").set({actual_price: 500});
});
after(() => env.stop());
beforeEach(async () => {
  env.razorpay.down = false;
  listingId = `l${++n}`;
  await Promise.all([
    db.doc(`listings/${listingId}`).set(draft("owner")),
    db.doc("users/owner").set({accountStatus: "active"}),
    db.doc("users/other").set({accountStatus: "active"}),
  ]);
});

test("a paid listing goes live for exactly the days that were bought", async () => {
  const o = await buy();
  assert.equal(o.amount, 10000);
  assert.equal((await listing()).status, "payment_pending");
  assert.equal((await verify(o, env.razorpay.pay(o.orderId))).status, "completed");
  const l = await listing();
  assert.deepEqual([l.visibility, l.status, daysLeft(l.expiryDate)], [true, "active", 7]);
});

test("the app callback alone does not activate anything", async () => {
  const o = await buy();
  const failed = env.razorpay.pay(o.orderId, {status: "failed"});
  assert.notEqual((await verify(o, failed)).status, "completed");
  assert.equal((await listing()).visibility, false);
});

test("an authorised payment is captured before activation", async () => {
  const o = await buy();
  const p = env.razorpay.pay(o.orderId, {status: "authorized"});
  assert.equal((await verify(o, p)).status, "completed");
  assert.equal(env.razorpay.payments[p.id].status, "captured");
});

test("a wrong signature, amount, order or caller is refused", async () => {
  const o = await buy();
  const p = env.razorpay.pay(o.orderId);
  assert.equal((await call(pay.verifyPaymentSignature, "owner",
      {orderId: o.orderId, paymentId: p.id, signature: "0".repeat(64)})).error, "permission-denied");
  assert.equal((await verify(o, p, "other")).error, "permission-denied");
  const cheap = env.razorpay.pay(o.orderId, {amount: 100});
  assert.ok((await verify(o, cheap)).error);
  assert.equal((await listing()).visibility, false);
});

test("a listing can only be bought by its owner, at its own type's price", async () => {
  await db.doc(`listings/${listingId}`).set(draft("owner", {type: "hostel"}));
  assert.equal((await buy("other", {type: "hostel"})).error, "permission-denied");
  assert.equal((await buy("owner", {type: "room"})).error, "invalid-argument");
  assert.equal((await buy("owner", {type: "hostel"})).amount, 50000);
});

test("changing the listing type after ordering does not activate it", async () => {
  const o = await buy();
  await db.doc(`listings/${listingId}`).update({type: "hostel"});
  await hook(env.razorpay.pay(o.orderId));
  assert.equal((await listing()).visibility, false);
  assert.equal((await order(o)).needsReview, true);
});

test("unknown plans, missing listings and hidden listings cannot be bought", async () => {
  assert.equal((await buy("owner", {planId: "Basic"})).error, "invalid-argument");
  assert.equal((await buy("owner", {type: "subscription", planId: "1Day"})).error,
      "invalid-argument");
  assert.equal((await buy("owner", {listingId: "nope"})).error, "not-found");
  await db.doc(`listings/${listingId}`).update({hidden: true});
  assert.equal((await buy()).error, "failed-precondition");
});

test("a suspended user cannot buy", async () => {
  await db.doc("users/owner").set({accountStatus: "suspended"});
  assert.equal((await buy()).error, "permission-denied");
});

test("webhook and callback at any spacing give one subscription", async () => {
  for (const gap of [0, 10, 20]) {
    const uid = await member();
    const o = await call(pay.createPaymentOrder, uid,
        {planId: "express_hunt", type: "subscription", listingId: "subscription"});
    const p = env.razorpay.pay(o.orderId);
    const first = hook(p);
    await new Promise((resolve) => setTimeout(resolve, gap));
    await Promise.all([first, verify(o, p, uid), hook(p, "order.paid")]);
    const all = await subs(uid);
    assert.equal(all.length, 1, `gap ${gap}`);
    assert.equal(daysLeft(all[0].data().expiresAt), 7);
  }
});

test("a repeated webhook does not add time", async () => {
  const o = await buy();
  const p = env.razorpay.pay(o.orderId);
  for (let i = 0; i < 3; i++) assert.equal(await hook(p), 200);
  assert.equal(await hook(p, "order.paid"), 200);
  assert.equal(daysLeft((await listing()).expiryDate), 7);
});

test("the webhook signature covers the exact bytes received", async () => {
  const o = await buy();
  const body = captured(env.razorpay.pay(o.orderId));
  const spaced = JSON.stringify(body, null, 2);
  assert.equal(await webhook(pay.handleRazorpayWebhookV2, body, {signature: "bad"}), 401);
  assert.equal((await listing()).visibility, false);
  assert.equal(await webhook(pay.handleRazorpayWebhookV2, body, {raw: spaced}), 200);
  assert.equal((await listing()).visibility, true);
});

test("relisting needs a new payment and gives one new activation", async () => {
  const o = await buy();
  const p = env.razorpay.pay(o.orderId);
  await verify(o, p);
  await db.doc(`listings/${listingId}`).update(
      {visibility: false, status: "expired", expiryDate: new Date(Date.now() - DAY)});
  await verify(o, p); // The old payment must not work again
  await hook(p);
  assert.equal((await listing()).visibility, false);

  const again = await buy();
  const p2 = env.razorpay.pay(again.orderId);
  await Promise.all([verify(again, p2), hook(p2)]);
  const l = await listing();
  assert.deepEqual([l.visibility, daysLeft(l.expiryDate)], [true, 7]);
});

test("paying again while live adds to the time left", async () => {
  for (const days of [7, 14]) {
    const o = await buy();
    await verify(o, env.razorpay.pay(o.orderId));
    assert.equal(daysLeft((await listing()).expiryDate), days);
  }
});

test("a payment that could not be applied is recovered", async () => {
  const o = await buy();
  const p = env.razorpay.pay(o.orderId);
  env.razorpay.down = true;
  assert.ok((await verify(o, p)).error);
  assert.equal((await listing()).visibility, false);
  env.razorpay.down = false;
  await makeDue(o);
  assert.equal((await pay.reconcilePaymentsNow()).fulfilled, 1);
  assert.equal((await listing()).visibility, true);
  assert.equal((await order(o)).nextCheckAt, undefined);
});

test("an order stuck by an earlier crash is recovered", async () => {
  const o = await buy();
  env.razorpay.pay(o.orderId);
  await db.doc(`payment_orders/${o.orderDocId}`)
      .update({status: "processing", fulfillmentStatus: "in_progress"});
  await makeDue(o);
  await pay.reconcilePaymentsNow();
  assert.equal((await listing()).visibility, true);
});

test("an unpaid order is checked later, then given up on", async () => {
  const o = await buy();
  await makeDue(o);
  await pay.reconcilePaymentsNow();
  assert.ok((await order(o)).nextCheckAt.toMillis() > Date.now());
  await db.doc(`payment_orders/${o.orderDocId}`)
      .update({createdAt: new Date(Date.now() - 8 * DAY)});
  await makeDue(o);
  await pay.reconcilePaymentsNow();
  assert.equal((await order(o)).status, "abandoned");
  await hook(env.razorpay.pay(o.orderId)); // Money that arrives late still counts
  assert.equal((await listing()).visibility, true);
});

test("money for a deleted listing is flagged for a person", async () => {
  const o = await buy();
  await db.doc(`listings/${listingId}`).delete();
  assert.equal(await hook(env.razorpay.pay(o.orderId)), 200);
  const saved = await order(o);
  assert.deepEqual([saved.status, saved.needsReview], ["paid", true]);
  assert.equal((await listing()), undefined);
});

test("a full refund ends the listing, a partial one does not", async () => {
  const o = await buy();
  const p = env.razorpay.pay(o.orderId);
  await verify(o, p);
  const refund = (amount) => webhook(pay.handleRazorpayWebhookV2, {event: "refund.processed",
    payload: {refund: {entity: {id: `r${amount}`, payment_id: p.id, amount}},
      payment: {entity: {...p, amount_refunded: amount}}}});
  await refund(4000);
  assert.equal((await listing()).visibility, true);
  await refund(10000);
  const l = await listing();
  assert.deepEqual([l.visibility, l.status], [false, "expired"]);
  await hook(p);
  assert.equal((await listing()).visibility, false);
  assert.equal((await order(o)).status, "refunded");
});

test("refunding one of two payments takes back only its own days", async () => {
  const first = await buy();
  const p1 = env.razorpay.pay(first.orderId);
  await verify(first, p1);
  const second = await buy();
  const p2 = env.razorpay.pay(second.orderId);
  await verify(second, p2);
  await webhook(pay.handleRazorpayWebhookV2, {event: "refund.processed",
    payload: {payment: {entity: {...p2, amount_refunded: p2.amount}}}});
  const l = await listing();
  assert.deepEqual([l.visibility, daysLeft(l.expiryDate)], [true, 7]);
});

test("a lost dispute ends premium", async () => {
  const uid = await member();
  const o = await call(pay.createPaymentOrder, uid,
      {planId: "precision_pro", type: "subscription"});
  const p = env.razorpay.pay(o.orderId);
  await verify(o, p, uid);
  const dispute = (event) => webhook(pay.handleRazorpayWebhookV2, {event,
    payload: {payment: {entity: p}, dispute: {entity: {id: "d", payment_id: p.id}}}});
  await dispute("payment.dispute.created");
  assert.equal((await order(o)).needsReview, true);
  assert.equal((await subs(uid))[0].data().status, "active");
  await dispute("payment.dispute.lost");
  assert.equal((await subs(uid))[0].data().status, "cancelled");
  await hook(p, "order.paid"); // Arriving late must not bring it back
  assert.equal((await subs(uid))[0].data().status, "cancelled");
  assert.equal((await order(o)).status, "charged_back");
});

test("one free listing per phone number, even at the same moment", async () => {
  const number = `+91900000${1000 + n}`;
  const second = `${listingId}b`;
  await db.doc(`listings/${second}`).set(draft("other"));
  const results = await Promise.all([
    call(free.claimFreeListing, "owner", {listingId}, phone(number)),
    call(free.claimFreeListing, "other", {listingId: second}, phone(number)),
  ]);
  assert.deepEqual(results.map((r) => r.error || "ok").sort(), ["already-exists", "ok"]);
  const live = [await listing(), await listing(second)].filter((l) => l.visibility);
  assert.equal(live.length, 1);
  assert.equal(daysLeft(live[0].expiryDate), 7);
  const claims = JSON.stringify((await db.collection("free_listing_claims").get())
      .docs.map((d) => [d.id, d.data()]));
  assert.ok(!claims.includes(number.slice(3)));
});

test("a free listing needs a verified phone, ownership and a new draft", async () => {
  const uid = await member();
  await db.doc(`listings/${listingId}`).update({userId: uid});
  const claim = (who, claims) => call(free.claimFreeListing, who, {listingId}, claims);
  assert.equal((await claim(uid, {})).error, "failed-precondition");
  assert.equal((await claim("other", phone(`+9181${n}`))).error, "permission-denied");
  await db.doc(`listings/${listingId}`).update({activatedAt: new Date(), status: "expired"});
  assert.equal((await claim(uid, phone(`+9182${n}`))).error, "failed-precondition");
});

test("a new phone number does not give the same person a second free listing", async () => {
  const uid = `u${++n}`;
  await db.doc(`listings/${uid}a`).set(draft(uid));
  await db.doc(`listings/${uid}b`).set(draft(uid));
  assert.ok((await call(free.claimFreeListing, uid, {listingId: `${uid}a`},
      phone(`+9183${n}`))).active);
  assert.equal((await call(free.claimFreeListing, uid, {listingId: `${uid}b`},
      phone(`+9184${n}`))).error, "already-exists");
});
