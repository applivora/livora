/**
 * All secret values live in one Secret Manager entry, as JSON:
 * RAZORPAY_KEY_SECRET, RAZORPAY_WEBHOOK_SECRET, FREE_LISTING_PHONE_KEY and,
 * later, BREVO_API_KEY. Google charges per stored version after the first six,
 * across all projects. Change a value with scripts/set-secret.js.
 */
const {defineJsonSecret} = require("firebase-functions/params");

const APP_SECRETS = defineJsonSecret("APP_SECRETS");

module.exports = {APP_SECRETS, secret: (name) => APP_SECRETS.value()[name] || ""};
