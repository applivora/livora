const {test, before, after, beforeEach} = require("node:test");
const assert = require("node:assert/strict");
const {start} = require("./harness");

let env; let db; let owner; let stranger; let admin; let suspended;
const soon = new Date(Date.now() + 864e5);
const far = new Date(Date.now() + 3e11);
const draft = (extra = {}) => ({userId: "owner", title: "Room", description: "Nice",
  type: "room", location: "Pune", rent: 9000, visibility: false, status: "draft",
  paymentStatus: "pending", ...extra});
const live = (extra = {}) => draft({visibility: true, status: "active",
  paymentStatus: "completed", expiryDate: soon, activatedAt: new Date(), ...extra});

const allowed = async (what) => assert.equal(await what, "allowed");
const denied = async (...what) => {
  for (const [i, w] of what.entries()) assert.equal(await w, "denied", `check ${i + 1}`);
};

before(async () => {
  env = await start("rules");
  db = env.db;
  owner = env.as("owner");
  stranger = env.as("stranger");
  suspended = env.as("suspended");
  admin = env.as("boss");
});
after(() => env.stop());
beforeEach(() => Promise.all([
  db.doc("users/owner").set({username: "O", accountStatus: "active", isPremium: false}),
  db.doc("users/owner/private/contact").set({email: "o@x.in", phone: "+919999999999"}),
  db.doc("users/owner/private/chat_quota").set({month: "2026_12", startedWith: ["a", "b"]}),
  db.doc("users/owner/subscriptions/s").set({status: "active", expiresAt: soon}),
  db.doc("users/stranger").set({username: "S", accountStatus: "active"}),
  db.doc("users/suspended").set({username: "X", accountStatus: "suspended"}),
  db.doc("users/boss").set({username: "B", accountStatus: "admin"}),
  db.doc("listings/draft").set(draft()),
  db.doc("listings/live").set(live()),
  db.doc("listings/expired").set(live({visibility: false, status: "expired"})),
  db.doc("listings/hidden").set(live({visibility: false, hidden: true})),
  db.doc("listings/hiddenDraft").set(draft({hidden: true})),
  db.doc("listings/flat").set(live({type: "flatmate", phone: "9999999999"})),
  db.doc("listings/banned").set(draft({userId: "suspended"})),
  db.doc("listings/new").delete(),
  db.doc("payment_orders/o").set({userId: "owner", status: "pending"}),
]));

test("an owner posts a draft, changes it and deletes it", async () => {
  await allowed(owner.set("listings/new", draft()));
  await allowed(owner.set("listings/new", draft({rent: 8000})));
  await allowed(owner.remove("listings/new"));
});

test("a draft waiting for payment can be saved again", async () => {
  await db.doc("listings/draft").update({status: "payment_pending"});
  await allowed(owner.set("listings/draft", draft({title: "Better"})));
});

test("an owner cannot publish without paying", async () => {
  await denied(
      owner.update("listings/draft", {visibility: true}),
      owner.update("listings/draft", {status: "active"}),
      owner.update("listings/draft", {paymentStatus: "completed"}),
      owner.update("listings/draft", {expiryDate: far}),
      owner.set("listings/new", live()),
      owner.set("listings/new", draft({activatedAt: new Date()})),
      owner.set("listings/new", draft({promotion: {isPromoted: true}})),
      owner.set("listings/new", draft({payment: {orderId: "x"}})));
});

test("an owner cannot relist or extend without paying", async () => {
  await denied(
      owner.update("listings/expired", {visibility: true, status: "active", expiryDate: far}),
      owner.update("listings/expired", {}, ["activatedAt"]),
      owner.set("listings/expired", draft()),
      owner.update("listings/live", {expiryDate: far}),
      owner.update("listings/live", {createdAt: new Date()}),
      owner.update("listings/live", {type: "hostel"}));
});

test("an owner can still correct the text of a live listing", async () => {
  await allowed(owner.update("listings/live", {title: "Sunny room", rent: 9500}));
  await denied(owner.update("listings/live", {rent: -5}),
      owner.update("listings/live", {title: ""}));
});

test("an owner cannot bring back a listing the team hid", async () => {
  await denied(
      owner.update("listings/hidden", {hidden: false}),
      owner.update("listings/hidden", {visibility: true}),
      owner.update("listings/hidden", {}, ["hidden"]),
      owner.set("listings/hiddenDraft", draft()));
});

test("nobody posts for, or changes, someone else", async () => {
  await denied(
      stranger.set("listings/new", draft()),
      stranger.update("listings/live", {title: "x"}),
      stranger.remove("listings/live"),
      owner.update("listings/live", {userId: "stranger"}));
});

test("a suspended user cannot post or edit, but can delete", async () => {
  await denied(suspended.set("listings/new", draft({userId: "suspended"})),
      suspended.update("listings/banned", {title: "x"}));
  await allowed(suspended.remove("listings/banned"));
});

test("searches show live listings only", async () => {
  await allowed(stranger.query("listings", {type: "room", visibility: true}));
  await allowed(owner.query("listings", {userId: "owner"}));
  await denied(stranger.query("listings", {type: "room"}),
      stranger.query("listings", {visibility: false}),
      stranger.query("listings", {userId: "owner"}),
      stranger.get("listings/draft"), stranger.get("listings/hidden"));
  await allowed(stranger.get("listings/live"));
  await allowed(owner.get("listings/hidden"));
});

test("flatmate posts need sign-in, carry no email and are 18+", async () => {
  await denied(env.as(null).get("listings/flat"),
      owner.set("listings/new", draft({type: "flatmate", email: "o@x.in"})),
      owner.set("listings/new", draft({type: "flatmate", age: 17})),
      owner.set("listings/new", draft({type: "flatmate", ageGroup: "16-17"})),
      owner.set("users/owner/private/age", {age: 17}));
  await allowed(stranger.get("listings/flat"));
  await allowed(owner.set("listings/new", draft({type: "flatmate", age: 18})));
  await allowed(owner.set("users/owner/private/age", {age: 18}));
});

test("the old listing collections are closed", async () => {
  for (const name of ["room_listings", "hostel_listings", "service_listings", "roomRequests"]) {
    await denied(owner.set(`${name}/x`, {userId: "stranger"}), owner.get(`${name}/x`));
  }
});

test("nobody gives themselves premium, admin or verification", async () => {
  await denied(
      owner.update("users/owner", {plans: ["Precision Pro"]}),
      owner.update("users/owner", {isPremium: true}),
      owner.update("users/owner", {accountStatus: "admin"}),
      owner.update("users/owner", {idVerified: true}),
      owner.update("users/owner", {phoneVerified: true}),
      owner.set("users/owner/subscriptions/mine", {status: "active", expiresAt: far}),
      owner.update("users/owner/subscriptions/s", {expiresAt: far}),
      env.as("new").set("users/new", {username: "N", plans: ["x"]}));
  await allowed(env.as("owner", {phone_number: "+919999999999"})
      .update("users/owner", {phoneVerified: true}));
});

test("a suspended user cannot lift their own suspension", () =>
  denied(suspended.update("users/suspended", {accountStatus: "active"})));

test("payment records are written by the server only", () => denied(
    owner.update("payment_orders/o", {status: "completed"}),
    owner.set("payment_orders/new", {userId: "owner"}),
    stranger.get("payment_orders/o"),
    owner.set("free_listing_claims/x", {uid: "owner"}),
    owner.get("free_listing_claims/x"),
    owner.set("webhook_events/x", {a: 1})));

test("contact details stay private", async () => {
  await allowed(stranger.get("users/owner"));
  await denied(stranger.get("users/owner/private/contact"),
      owner.update("users/owner", {email: "o@x.in"}),
      owner.update("users/owner", {phone: "+919999999999"}),
      owner.update("users/owner", {fcmToken: "t"}),
      owner.update("users/owner", {currentChatRoom: "a_b"}),
      env.as("new").set("users/new", {username: "N", phone: "1"}));
  await allowed(owner.get("users/owner/private/contact"));
  await allowed(owner.set("users/owner/private/contact", {email: "new@x.in"}));
});

test("a profile saved before the move still works, and can drop the old fields", async () => {
  await db.doc("users/owner").update({email: "old@x.in", phone: "1", plans: []});
  await allowed(owner.update("users/owner", {username: "New"}));
  await allowed(owner.update("users/owner", {}, ["email", "phone"]));
});

test("the free chat count cannot be reset", () =>
  denied(owner.set("users/owner/private/chat_quota", {month: "2026_12", startedWith: []})));

test("admins review IDs directly, but moderate through the server", async () => {
  await allowed(admin.update("users/owner", {idStatus: "verified", idVerified: true}));
  await allowed(admin.get("listings/hidden"));
  await denied(admin.update("users/owner", {accountStatus: "suspended"}),
      admin.update("listings/live", {visibility: false, hidden: true}));
});

// ---- chat ----

const ROOM = "owner_stranger";
const PART = `chat_rooms/${ROOM}/messages/2026_12`;
const msg = (senderId, receiverId, extra = {}) =>
  ({senderId, receiverId, content: "hello", timestamp: 1, isRead: false, ...extra});
const delivery = (from, to, key = "n1") => {
  const room = [from, to].sort().join("_");
  const participants = {[from]: true, [to]: true};
  const summary = {lastMessage: "hello", lastMessageTime: 2, lastSenderId: from};
  return {
    [`chat_rooms/${room}/participants`]: participants,
    [`chat_rooms/${room}/metadata`]: {...summary, participants, lastMessageId: key},
    [`chat_rooms/${room}/messages/2026_12/${key}`]: msg(from, to),
    [`user_chats/${from}/${room}`]: {...summary, otherUserId: to},
    [`user_chats/${to}/${room}`]: {...summary, otherUserId: from},
  };
};
const chat = (uid) => env.chatAs(uid);
const seed = () => env.rtdb.ref().set({
  suspended: {suspended: true},
  chat_access: {owner_suspended: true, new_owner: true},
  users: {owner: {fcmToken: "t"}},
  chat_rooms: {[ROOM]: {
    participants: {owner: true, stranger: true},
    metadata: {participants: {owner: true, stranger: true}, lastMessage: "h",
      lastMessageTime: 1, lastSenderId: "owner"},
    messages: {"2026_12": {m1: msg("owner", "stranger")}},
  }},
});

test("people in a conversation can write, and mark messages as read", async () => {
  await seed();
  await allowed(chat("stranger").update("", delivery("stranger", "owner")));
  await allowed(chat("stranger").update(`${PART}/m1`, {isRead: true}));
  await allowed(chat("owner").get(`chat_rooms/${ROOM}`));
});

test("a new conversation needs the server's permission", async () => {
  await seed();
  await allowed(chat("new").update("", delivery("new", "owner")));
  await denied(chat("zed").update("", delivery("zed", "owner")),
      chat("zed").set("chat_access/owner_zed", true),
      chat("zed").set("user_chats/owner/owner_zed",
          {otherUserId: "zed", lastMessage: "x", lastMessageTime: 1, lastSenderId: "zed"}));
});

test("a suspended user cannot send messages", async () => {
  await seed();
  await denied(chat("suspended").update("", delivery("suspended", "owner")),
      chat("suspended").remove("suspended/suspended"));
});

test("messages cannot be deleted, forged or changed", async () => {
  await seed();
  await denied(
      chat("stranger").remove(`${PART}/m1`),
      chat("stranger").remove(`chat_rooms/${ROOM}`),
      chat("stranger").remove(`chat_rooms/${ROOM}/metadata`),
      chat("stranger").remove("user_chats/owner/owner_stranger"),
      chat("stranger").set(`${PART}/m1/content`, "forged"),
      chat("owner").set(`${PART}/m1/content`, "rewritten"),
      chat("stranger").set(`${PART}/m2`, msg("owner", "stranger")),
      chat("zed").get(`chat_rooms/${ROOM}`),
      chat("zed").set(`${PART}/m2`, msg("zed", "owner")));
});

test("push tokens in the chat database are private", async () => {
  await seed();
  await denied(chat("stranger").get("users/owner"));
});
