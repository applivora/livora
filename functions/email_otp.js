/**
 * Email verification by 6-digit code, sent through Brevo.
 *
 * Setup (once): node scripts/set-secret.js staging BREVO_API_KEY, then deploy.
 * The sender address must be a verified sender in Brevo.
 */
const crypto = require("crypto");
const { HttpsError } = require("firebase-functions/v2/https");
const { defineString } = require("firebase-functions/params");
const logger = require("firebase-functions/logger");
const admin = require("firebase-admin");
const { secret } = require("./secrets");

const EMAIL_SENDER = defineString("EMAIL_SENDER", { default: "livora.app@gmail.com" });

const CODE_MINUTES = 10;
const RESEND_SECONDS = 60;
const MAX_ATTEMPTS = 5;
const MAX_PER_DAY = 5;
// Brevo's free plan sends 300 a day. Leave a little room.
const MAX_TOTAL_PER_DAY = 290;

const sha = (text) => crypto.createHash("sha256").update(text).digest("hex");

/** Built with its dependencies passed in so it can be tested. */
function createEmailOtp({ db, auth, send, pepper, now = Date.now,
  makeCode = () => String(crypto.randomInt(0, 1000000)).padStart(6, "0") }) {
  const otpRef = (uid) => db.collection("email_otps").doc(uid);
  const hash = (uid, email, code) =>
    crypto.createHmac("sha256", pepper()).update(`${uid}|${email}|${code}`).digest("hex");
  const markVerified = (uid) => db.collection("users").doc(uid).set({
    emailVerified: true,
    verifiedAt: admin.firestore.FieldValue.serverTimestamp(),
  }, { merge: true });

  async function request(uid, typedEmail) {
    const user = await auth.getUser(uid);
    // An account that already has an email can only verify that one
    const email = String(user.email || typedEmail || "").trim().toLowerCase();
    if (user.email && user.emailVerified) {
      await markVerified(uid);
      return { verified: true };
    }
    if (email.length > 254 || !/^[^\s@<>,;"]+@[^\s@<>,;"]+\.[^\s@<>,;"]+$/.test(email)) {
      throw new HttpsError("invalid-argument", "Enter a valid email address.");
    }

    const time = now();
    const day = new Date(time).toISOString().slice(0, 10);
    const code = makeCode();
    const targetRef = db.collection("email_otp_limits").doc(`to_${sha(email)}`);
    const totalRef = db.collection("email_otp_limits").doc("total");
    await db.runTransaction(async (tx) => {
      const [mine, target, total] = await tx.getAll(otpRef(uid), targetRef, totalRef);
      const sentToday = (doc) => doc.get("day") === day ? doc.get("sent") : 0;
      if (mine.exists && time - mine.get("sentAt") < RESEND_SECONDS * 1000) {
        throw new HttpsError("resource-exhausted", "Wait a minute before asking for another code.");
      }
      if (sentToday(mine) >= MAX_PER_DAY || sentToday(target) >= MAX_PER_DAY) {
        throw new HttpsError("resource-exhausted", "Too many codes today. Try again tomorrow.");
      }
      if (sentToday(total) >= MAX_TOTAL_PER_DAY) {
        throw new HttpsError("unavailable", "Codes are not available right now. Use the email link instead.");
      }
      tx.set(otpRef(uid), {
        email,
        hash: hash(uid, email, code),
        attempts: 0,
        sentAt: time,
        expiresAt: time + CODE_MINUTES * 60 * 1000,
        day,
        sent: sentToday(mine) + 1,
      });
      tx.set(targetRef, { day, sent: sentToday(target) + 1 });
      tx.set(totalRef, { day, sent: sentToday(total) + 1 });
    });

    try {
      await send(email, code);
    } catch (e) {
      logger.error("Could not send email code", { uid, reason: e.message });
      await otpRef(uid).update({ hash: null, sentAt: 0 });
      throw new HttpsError("unavailable", "Could not send the code. Use the email link instead.");
    }
    return { verified: false, resendSeconds: RESEND_SECONDS };
  }

  async function verify(uid, typedCode) {
    const code = String(typedCode || "").trim();
    if (!/^\d{6}$/.test(code)) {
      throw new HttpsError("invalid-argument", "Enter the 6-digit code.");
    }
    // Wrong tries must be saved, so the transaction returns instead of throwing
    const result = await db.runTransaction(async (tx) => {
      const doc = await tx.get(otpRef(uid));
      const data = doc.data();
      if (!data || !data.hash || now() > data.expiresAt) {
        return { error: "This code has expired. Ask for a new one." };
      }
      if (data.attempts >= MAX_ATTEMPTS) {
        return { error: "Too many wrong tries. Ask for a new code." };
      }
      const right = crypto.timingSafeEqual(
        Buffer.from(data.hash, "hex"),
        Buffer.from(hash(uid, data.email, code), "hex"),
      );
      if (!right) {
        tx.update(doc.ref, { attempts: data.attempts + 1 });
        return { error: "That code is not right. Check the email and try again." };
      }
      tx.update(doc.ref, { hash: null });
      return { email: data.email };
    });
    if (result.error) throw new HttpsError("failed-precondition", result.error);

    const user = await auth.getUser(uid);
    if (user.email && user.email.toLowerCase() !== result.email) {
      throw new HttpsError("failed-precondition", "Your email has changed. Ask for a new code.");
    }
    try {
      await auth.updateUser(uid, user.email ?
        { emailVerified: true } :
        { email: result.email, emailVerified: true });
    } catch (e) {
      if (e.code === "auth/email-already-exists") {
        throw new HttpsError("already-exists", "Another Livora account already uses this email.");
      }
      throw e;
    }
    await markVerified(uid);
    return { verified: true };
  }

  return { request, verify };
}

async function sendWithBrevo(email, code) {
  const response = await fetch("https://api.brevo.com/v3/smtp/email", {
    method: "POST",
    headers: { "api-key": secret("BREVO_API_KEY"), "content-type": "application/json" },
    signal: AbortSignal.timeout(15000),
    body: JSON.stringify({
      sender: { name: "Livora", email: EMAIL_SENDER.value() },
      to: [{ email }],
      subject: `${code} is your Livora code`,
      textContent: `Your Livora code is ${code}. It works for ${CODE_MINUTES} minutes.\n\n` +
        "If you did not ask for it, ignore this email.",
      htmlContent: "<div style=\"font-family:sans-serif;font-size:16px\">" +
        "<p>Your Livora code is</p>" +
        `<p style="font-size:32px;letter-spacing:6px"><b>${code}</b></p>` +
        `<p>It works for ${CODE_MINUTES} minutes. If you did not ask for it, ignore this email.</p></div>`,
    }),
  });
  if (!response.ok) throw new Error(`Brevo answered ${response.status}`);
}

const service = () => createEmailOtp({
  db: admin.firestore(),
  auth: admin.auth(),
  send: sendWithBrevo,
  pepper: () => secret("BREVO_API_KEY"),
});

/** Checks the sign-in, and that e-mail is set up at all. */
function uidOf(request) {
  if (!request.auth) throw new HttpsError("unauthenticated", "Sign in first.");
  if (!secret("BREVO_API_KEY")) {
    throw new HttpsError("unavailable", "Email codes are not available yet.");
  }
  return request.auth.uid;
}

exports.requestEmailOtp = async (request) =>
  service().request(uidOf(request), request.data && request.data.email);
exports.verifyEmailOtp = async (request) =>
  service().verify(uidOf(request), request.data && request.data.code);
exports.createEmailOtp = createEmailOtp;
