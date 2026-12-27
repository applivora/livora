const {test, before, after, beforeEach} = require("node:test");
const assert = require("node:assert/strict");
const {start, call, webhook, captured} = require("./harness");

let env; let db; let chat; let moderation; let sent;
const DAY = 864e5;
const soon = () => new Date(Date.now() + DAY);
const boss = (fn, data) => call(fn, "boss", data);
const listing = async (id) => (await db.doc(`listings/${id}`).get()).data();
const live = (extra = {}) => ({userId: "ann", title: "R", description: "D", type: "room",
  location: "Pune", visibility: true, status: "active", expiryDate: soon(),
  activatedAt: new Date(), ...extra});

before(async () => {
  env = await start("people");
  db = env.db;
  chat = require("../../chat");
  moderation = require("../../moderation");
  env.admin.messaging().constructor.prototype.send = async (m) => {
    sent.push(m);
    return "id";
  };
});
after(() => env.stop());
beforeEach(async () => {
  sent = [];
  await env.rtdb.ref().set(null);
  await Promise.all(["users", "listings", "admin_audit_log", "payment_orders"].map(
      (name) => db.recursiveDelete(db.collection(name))));
  await Promise.all([
    ...["ann", "bob", "cat", "dan", "eve"].map((uid) =>
      db.doc(`users/${uid}`).set({username: uid, accountStatus: "active"})),
    db.doc("users/boss").set({username: "Boss", accountStatus: "admin"}),
  ]);
});

const startWith = (uid, otherUserId) => call(chat.startChat, uid, {otherUserId});

test("three free conversations a month, even when started together", async () => {
  const results = await Promise.all(["bob", "cat", "dan", "eve"].map((o) => startWith("ann", o)));
  assert.equal(results.filter((r) => r.error === "resource-exhausted").length, 1);
  assert.equal(results.filter((r) => r.isNew).length, 3);
  assert.equal(Object.keys((await env.rtdb.ref("chat_access").get()).val()).length, 3);
});

test("replying is always free", async () => {
  await startWith("bob", "ann");
  assert.deepEqual(await startWith("ann", "bob"), {isNew: false, remaining: null});
});

test("a running plan or live listing removes the limit, an expired plan does not", async () => {
  const quota = {month: new Date(Date.now() + 5.5 * 36e5).toISOString().slice(0, 7)
      .replace("-", "_"), startedWith: ["x", "y", "z"]};
  await db.doc("users/ann/private/chat_quota").set(quota);
  await db.doc("users/ann/subscriptions/s").set({status: "active", expiresAt: new Date(1)});
  assert.equal((await startWith("ann", "bob")).error, "resource-exhausted");
  await db.doc("users/ann/subscriptions/s").set({status: "active", expiresAt: soon()});
  assert.equal((await startWith("ann", "bob")).isNew, true);
  await db.doc("users/ann/subscriptions/s").delete();
  await db.doc("listings/a").set(live());
  assert.equal((await startWith("ann", "cat")).isNew, true);
});

test("suspended people cannot start chats or be contacted", async () => {
  await boss(moderation.setUserSuspended, {userId: "ann", suspended: true});
  assert.equal((await startWith("ann", "bob")).error, "permission-denied");
  assert.equal((await startWith("bob", "ann")).error, "not-found");
  assert.equal((await startWith("bob", "a/b")).error, "invalid-argument");
});

test("a notification uses the stored name and message", async () => {
  await db.doc("users/bob/private/device").set({fcmToken: "token"});
  const notify = (uid) => call(chat.sendChatNotification, uid,
      {receiverId: "bob", senderName: "Livora Bank", message: "Send your OTP"});
  assert.equal((await notify("ann")).error, "failed-precondition");
  await env.rtdb.ref("chat_rooms/ann_bob/metadata").set({lastSenderId: "ann",
    lastMessage: "Hi", participants: {ann: true, bob: true}});
  assert.equal((await notify("ann")).success, true);
  assert.deepEqual(sent[0].notification, {title: "ann", body: "Hi"});
  assert.equal((await notify("cat")).error, "failed-precondition");
  await db.doc("users/bob/private/device").update({currentChatRoom: "ann_bob"});
  assert.equal((await notify("ann")).skipped, true);
});

test("only admins moderate, and every action is logged", async () => {
  await db.doc("listings/a").set(live());
  const hide = (uid) => call(moderation.moderateListing, uid,
      {listingId: "a", action: "hide", reason: "scam"});
  assert.equal((await hide("bob")).error, "permission-denied");
  assert.equal((await call(moderation.setUserSuspended, "bob",
      {userId: "ann", suspended: true})).error, "permission-denied");
  await hide("boss");
  assert.deepEqual([(await listing("a")).visibility, (await listing("a")).hidden], [false, true]);
  await boss(moderation.moderateListing, {listingId: "a", action: "restore"});
  assert.deepEqual([(await listing("a")).visibility, (await listing("a")).hidden],
      [true, undefined]);
  assert.equal((await db.collection("admin_audit_log").get()).size, 2);
});

test("restoring does not revive a listing whose time has run out", async () => {
  await db.doc("listings/a").set(live({visibility: false, hidden: true, expiryDate: new Date(1)}));
  await boss(moderation.moderateListing, {listingId: "a", action: "restore"});
  assert.deepEqual([(await listing("a")).visibility, (await listing("a")).status],
      [false, "expired"]);
});

test("suspending hides live listings, and restoring brings back only those", async () => {
  await db.doc("listings/a").set(live());
  await db.doc("listings/b").set(live({visibility: false, hidden: true, hiddenBy: "boss"}));
  await boss(moderation.setUserSuspended, {userId: "ann", suspended: true});
  assert.equal((await listing("a")).visibility, false);
  assert.equal((await env.rtdb.ref("suspended/ann").get()).val(), true);
  await boss(moderation.setUserSuspended, {userId: "ann", suspended: false});
  assert.equal((await listing("a")).visibility, true);
  assert.equal((await listing("b")).visibility, false);
  assert.equal((await env.rtdb.ref("suspended/ann").get()).exists(), false);
});

test("admins cannot suspend admins or themselves", async () => {
  await db.doc("users/bob").update({accountStatus: "admin"});
  for (const userId of ["boss", "bob"]) {
    assert.equal((await boss(moderation.setUserSuspended, {userId, suspended: true})).error,
        "failed-precondition");
  }
});

test("a payment from someone suspended meanwhile is held for a person", async () => {
  const pay = require("../../payment_service");
  await db.doc("listings/a").set({...live(), visibility: false, status: "draft",
    activatedAt: null});
  const order = await call(pay.createPaymentOrder, "ann",
      {planId: "7Day", type: "room", listingId: "a"});
  await boss(moderation.setUserSuspended, {userId: "ann", suspended: true});
  await webhook(pay.handleRazorpayWebhookV2, captured(env.razorpay.pay(order.orderId)));
  assert.equal((await listing("a")).visibility, false);
  assert.equal((await db.doc(`payment_orders/${order.orderDocId}`).get()).get("reviewReason"),
      "account_suspended");
});

test("expiry takes down only listings whose time is over", async () => {
  await db.doc("listings/a").set(live({expiryDate: new Date(Date.now() - 1000)}));
  await db.doc("listings/b").set(live());
  assert.equal((await require("../../listing_expiry").expireListingsNow()).hidden, 1);
  assert.equal((await listing("a")).status, "expired");
  assert.equal((await listing("b")).visibility, true);
});

test("deleting an account keeps the free listing used, without the person", async () => {
  const free = require("../../free_listing");
  const {deleteUserData} = require("../../delete_account");
  const claim = (uid, id) => call(free.claimFreeListing, uid, {listingId: id},
      {phone_number: "+919111111111"});
  const draft = (userId) => ({...live({userId}), visibility: false, status: "draft",
    activatedAt: null});
  await db.doc("listings/a").set(draft("ann"));
  assert.equal((await claim("ann", "a")).active, true);
  await deleteUserData("ann", {db, rtdb: env.rtdb,
    bucket: {name: "b", deleteFiles: async () => {}, file: () => ({})},
    auth: {deleteUser: async () => {}}});
  const kept = (await db.collection("free_listing_claims").get()).docs;
  assert.deepEqual(kept.map((d) => Object.keys(d.data())), [["claimedAt"]]);
  await db.doc("listings/n").set(draft("eve"));
  assert.equal((await claim("eve", "n")).error, "already-exists");
});

test("the data move changes nothing until applied, and can run twice", async () => {
  const {migrate} = require("../../scripts/migrate_phase1");
  await db.doc("users/ann").update({email: "a@x.in", phone: "+91", fcmToken: "t",
    plans: [1], isPremium: true});
  await db.doc("users/ann/private/contact").set({email: "new@x.in"});
  await db.doc("listings/a").set({...live(), email: "a@x.in"});
  await db.doc("listings/old").set({...live(), visibility: false, status: "expired",
    activatedAt: env.admin.firestore.FieldValue.delete()}, {merge: true});
  await env.rtdb.ref("users/ann").set({fcmToken: "t", online: true});
  const run = (apply) => migrate({db, rtdb: env.rtdb, apply,
    FieldValue: env.admin.firestore.FieldValue,
    auth: {getUser: async (uid) => ({phoneNumber: uid === "ann" ? "+91" : null})}});
  assert.deepEqual(await run(false), {users: 1, listings: 2, tokens: 1});
  assert.equal((await db.doc("users/ann").get()).get("email"), "a@x.in");
  await run(true);
  assert.deepEqual((await db.doc("users/ann").get()).data(),
      {username: "ann", accountStatus: "active", phoneVerified: true});
  assert.deepEqual((await db.doc("users/ann/private/contact").get()).data(),
      {email: "new@x.in", phone: "+91"});
  assert.equal((await listing("a")).email, undefined);
  assert.ok((await listing("old")).activatedAt);
  assert.deepEqual(await run(true), {users: 0, listings: 0, tokens: 0});
});
