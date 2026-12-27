/** Starting conversations, and telling people about new messages. */
const admin = require("firebase-admin");
const {onCall, HttpsError} = require("firebase-functions/v2/https");
const logger = require("firebase-functions/logger");
const {requireActiveUser} = require("./accounts");

/** New conversations a month without a plan or a live listing. Same as the app. */
const FREE_CHATS = 3;

const roomOf = (a, b) => [a, b].sort().join("_");
const inFuture = (stamp) => Boolean(stamp && stamp.toMillis && stamp.toMillis() > Date.now());

/** Months turn over at midnight in India, where the app is used. */
const currentMonth = () => new Intl.DateTimeFormat("en-CA",
    {timeZone: "Asia/Kolkata", year: "numeric", month: "2-digit"})
    .format(new Date()).slice(0, 7).replace("-", "_");

function otherPerson(uid, value) {
  if (typeof value !== "string" || !/^[\w:-]{1,128}$/.test(value) || value === uid) {
    throw new HttpsError("invalid-argument", "Choose someone to chat with.");
  }
  return value;
}

/**
 * Lets the caller write to someone for the first time. The chat rules refuse
 * new conversations that did not come through here.
 */
exports.startChat = onCall({maxInstances: 10}, async (request) => {
  const uid = await requireActiveUser(request);
  const other = otherPerson(uid, request.data && request.data.otherUserId);
  const db = admin.firestore();
  const rtdb = admin.database();
  const room = roomOf(uid, other);

  const [access, metadata] = await Promise.all([
    rtdb.ref(`chat_access/${room}`).get(), rtdb.ref(`chat_rooms/${room}/metadata`).get()]);
  if (access.exists() || metadata.exists()) return {isNew: false, remaining: null};

  const me = db.collection("users").doc(uid);
  const [profile, target, subscriptions, listings] = await Promise.all([
    me.get(), db.collection("users").doc(other).get(), me.collection("subscriptions").get(),
    db.collection("listings").where("userId", "==", uid).where("visibility", "==", true).get()]);
  if (!target.exists || target.get("accountStatus") === "suspended") {
    throw new HttpsError("not-found", "This person is no longer on Livora.");
  }
  const unlimited = profile.get("accountStatus") === "admin" ||
    subscriptions.docs.some((d) => d.get("status") === "active" && inFuture(d.get("expiresAt"))) ||
    listings.docs.some((d) => inFuture(d.get("expiryDate")));

  let remaining = null;
  if (!unlimited) {
    const quotaRef = me.collection("private").doc("chat_quota");
    remaining = await db.runTransaction(async (tx) => {
      const saved = (await tx.get(quotaRef)).data();
      const month = currentMonth();
      const people = saved && saved.month === month && Array.isArray(saved.startedWith) ?
        saved.startedWith : [];
      if (people.includes(other)) return FREE_CHATS - people.length;
      if (people.length >= FREE_CHATS) {
        throw new HttpsError("resource-exhausted", "Your free chats for this month are used.");
      }
      tx.set(quotaRef, {month, startedWith: [...people, other]});
      return FREE_CHATS - people.length - 1;
    });
  }
  await rtdb.ref(`chat_access/${room}`).set(true);
  return {isNew: true, remaining};
});

/**
 * Tells the other person about the latest message. The name and the text come
 * from our own records, so nobody can send notifications with made-up content.
 */
exports.sendChatNotification = onCall({maxInstances: 10}, async (request) => {
  const uid = await requireActiveUser(request);
  const receiverId = otherPerson(uid, request.data && request.data.receiverId);
  const room = roomOf(uid, receiverId);
  const latest = (await admin.database().ref(`chat_rooms/${room}/metadata`).get()).val();
  if (!latest || latest.lastSenderId !== uid || !latest.participants ||
      latest.participants[receiverId] !== true) {
    throw new HttpsError("failed-precondition", "There is no new message.");
  }

  const users = admin.firestore().collection("users");
  const deviceRef = users.doc(receiverId).collection("private").doc("device");
  const [sender, device] = await Promise.all([users.doc(uid).get(), deviceRef.get()]);
  if (device.get("currentChatRoom") === room) return {success: true, skipped: true};
  const token = device.get("fcmToken");
  if (!token) return {success: false};

  const senderName = String(sender.get("username") || "Someone").slice(0, 60);
  const message = String(latest.lastMessage).slice(0, 200);
  try {
    await admin.messaging().send({
      token,
      notification: {title: senderName, body: message},
      data: {type: "chat_message", senderId: uid, senderName, chatRoomId: room, message,
        click_action: "FLUTTER_NOTIFICATION_CLICK"},
      android: {notification: {channelId: "chat_notifications", priority: "high",
        defaultSound: true, defaultVibrateTimings: true}},
      apns: {payload: {aps: {sound: "default", badge: 1}}},
    });
  } catch (e) {
    logger.warn("Notification not sent", {code: e.code});
    return {success: false};
  }
  return {success: true};
});
