const { test } = require("node:test");
const assert = require("node:assert/strict");
const { withValue } = require("../../scripts/set-secret");

test("changing one secret keeps the others", () => {
  assert.deepEqual(withValue({ RAZORPAY_WEBHOOK_SECRET: "a", RAZORPAY_KEY_SECRET: "old" },
    "RAZORPAY_KEY_SECRET", " new\r\n"), { RAZORPAY_WEBHOOK_SECRET: "a", RAZORPAY_KEY_SECRET: "new" });
});

test("bad names, empty values and a new phone key are refused", () => {
  assert.throws(() => withValue({}, "OTHER", "x"));
  assert.throws(() => withValue({}, "BREVO_API_KEY", "  "));
  assert.throws(() => withValue({ FREE_LISTING_PHONE_KEY: "a" }, "FREE_LISTING_PHONE_KEY", "b"));
});
