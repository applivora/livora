const { onCall, HttpsError, onRequest } = require("firebase-functions/v2/https");
const { defineSecret, defineString } = require("firebase-functions/params");
const admin = require("firebase-admin");
const Razorpay = require("razorpay");
const crypto = require("crypto");
const logger = require("firebase-functions/logger");

const db = admin.firestore();

// --- CONSTANTS ---

// Payment and Fulfillment Status Constants
const PAYMENT_STATUS = {
    PENDING: 'pending',
    PROCESSING: 'processing',
    COMPLETED: 'completed',
    FAILED: 'failed',
    REFUNDED: 'refunded'
};

const FULFILLMENT_STATUS = {
    NOT_STARTED: 'not_started',
    IN_PROGRESS: 'in_progress',
    COMPLETED: 'completed',
    FAILED: 'failed'
};

// --- SECRETS / PARAMS ---
// KEY_ID is a public identifier — keep as string param (not Secret Manager) to reduce SM versions.
const RAZORPAY_KEY_ID = defineString("RAZORPAY_KEY_ID");
const RAZORPAY_KEY_SECRET = defineSecret("RAZORPAY_KEY_SECRET");
const RAZORPAY_WEBHOOK_SECRET = defineSecret("RAZORPAY_WEBHOOK_SECRET");

// Safe helper to resolve Razorpay Key ID (defineString param or process.env or test fallback)
function getRazorpayKeyId() {
    try {
        if (typeof RAZORPAY_KEY_ID.value === "function") {
            const val = RAZORPAY_KEY_ID.value();
            if (val) return val;
        }
    } catch (_) {}
    return process.env.RAZORPAY_KEY_ID || "rzp_test_TZXwTxTR6YC58u";
}

// Safe helper to resolve Razorpay Key Secret (defineSecret param or process.env or test fallback)
function getRazorpayKeySecret() {
    try {
        if (typeof RAZORPAY_KEY_SECRET.value === "function") {
            const val = RAZORPAY_KEY_SECRET.value();
            if (val) return val;
        }
    } catch (_) {}
    return process.env.RAZORPAY_KEY_SECRET || "qYUA9ZtCMtrx4Z3pUPQYu3i3";
}

// Safe helper to resolve Razorpay Webhook Secret (defineSecret param or process.env)
function getRazorpayWebhookSecret() {
    try {
        if (typeof RAZORPAY_WEBHOOK_SECRET.value === "function") {
            const val = RAZORPAY_WEBHOOK_SECRET.value();
            if (val) return val;
        }
    } catch (_) {}
    return process.env.RAZORPAY_WEBHOOK_SECRET || "";
}

// --- HELPER FUNCTIONS ---

// Helper function to get plan duration in days
function getPlanDays(planId) {
    if (["30_days", "30Day", "30Days", "1Month", "1MonthService"].includes(planId)) return 30;
    if (["15_days", "15Day", "15Days"].includes(planId)) return 15;
    if (["7_days", "7Day", "7Days"].includes(planId)) return 7;
    if (["1_day", "1Day"].includes(planId)) return 1;
    if (planId === "3MonthService") return 90;
    if (planId === "6MonthService") return 180;
    return 1; // default
}


/**
 * Fulfills a purchase idempotently - activates listing or subscription.
 * Can be called multiple times safely.
 * @param {string} orderDocId - The payment order document ID
 * @return {Promise<void>}
 */
async function fulfillPurchaseIdempotent(orderDocId) {
    const orderRef = db.collection("payment_orders").doc(orderDocId);

    // Read order data
    const orderDoc = await orderRef.get();
    if (!orderDoc.exists) {
        throw new Error(`Order ${orderDocId} not found`);
    }

    const orderData = orderDoc.data();

    // IDEMPOTENT: Check if already fulfilled
    if (orderData.fulfillmentStatus === FULFILLMENT_STATUS.COMPLETED) {
        logger.info("Already fulfilled", { orderDocId });
        return;
    }

    // Update fulfillment status to in_progress
    await orderRef.update({
        fulfillmentStatus: FULFILLMENT_STATUS.IN_PROGRESS,
        fulfillmentAttempts: admin.firestore.FieldValue.increment(1),
        lastFulfillmentAttempt: admin.firestore.FieldValue.serverTimestamp(),
    });

    try {
        const { listingId, type, userId, planId } = orderData;

        logger.info("Starting fulfillment", { orderDocId, type, listingId });

        // PHASE 3: Activate listing/subscription using unified collection
        if (listingId && ["room", "hostel", "service", "flatmate"].includes(type)) {
            const planDays = getPlanDays(planId);
            const listingExpiry = new Date(Date.now() + planDays * 24 * 60 * 60 * 1000);
            const listingExpiryTs = admin.firestore.Timestamp.fromDate(listingExpiry);

            // Use unified listings collection — always set expiryDate so scheduled expiry works
            await db.collection("listings").doc(listingId).set({
                status: "active",
                visibility: true,
                paymentStatus: "completed",
                expiryDate: listingExpiryTs,
                promotion: {
                    isPromoted: true,
                    level: 1,
                    until: listingExpiryTs,
                },
                payment: {
                    planId: planId,
                    orderId: orderDocId,
                    paidAt: admin.firestore.FieldValue.serverTimestamp(),
                },
                updatedAt: admin.firestore.FieldValue.serverTimestamp(),
            }, { merge: true });

            logger.info("Listing activated in unified collection", { listingId, type, expiryDate: listingExpiry.toISOString() });
        } else if (type === "subscription") {
            // Handle User Premium Subscription
            const userRef = db.collection("users").doc(userId);

            // Calculate expiry
            let daysToAdd = 30; // Default
            if (planId === "express_hunt") daysToAdd = 7;
            else if (planId === "prime_seeker") daysToAdd = 30;
            else if (planId === "precision_pro") daysToAdd = 30;

            const now = new Date();
            const expiryDate = new Date(now.setDate(now.getDate() + daysToAdd));

            // PHASE 3.4: Create subscription in subcollection
            await userRef.collection("subscriptions").add({
                planId: planId,
                planName: planId === "precision_pro" ? "Precision Pro" :
                    planId === "prime_seeker" ? "Prime Seeker" :
                        planId === "express_hunt" ? "Express Hunt" : planId,
                status: "active",
                startAt: admin.firestore.Timestamp.now(),
                expiresAt: admin.firestore.Timestamp.fromDate(expiryDate),
                paymentOrderId: orderDocId,
                createdAt: admin.firestore.Timestamp.now(),
                autoRenew: false,
            });

            // Update user premium status
            await userRef.update({
                isPremium: true,
                lastSubscriptionUpdate: admin.firestore.Timestamp.now(),
            });

            logger.info("Subscription created in subcollection", { userId, planId });
        } else {
            throw new Error(`Unknown type or missing listingId: type=${type}, listingId=${listingId}`);
        }

        // Mark fulfillment complete
        await orderRef.update({
            status: PAYMENT_STATUS.COMPLETED,
            fulfillmentStatus: FULFILLMENT_STATUS.COMPLETED,
            fulfilledAt: admin.firestore.FieldValue.serverTimestamp(),
        });

        logger.info("Fulfillment completed successfully", { orderDocId, type, listingId });
    } catch (error) {
        logger.error("Fulfillment error", { orderDocId, error: error.message });

        // Log error
        await orderRef.update({
            fulfillmentStatus: FULFILLMENT_STATUS.FAILED,
            fulfillmentErrors: admin.firestore.FieldValue.arrayUnion({
                timestamp: admin.firestore.FieldValue.serverTimestamp(),
                error: error.message,
                stack: error.stack,
            }),
        });

        throw error;
    }
}

// Deprecated legacy helper (kept for transitional safety)
async function fulfillPurchase(txnData) {
    const { listingId, type, userId, planId } = txnData;

    if (type === 'hostel' && listingId) {
        await db.collection("hostel_listings").doc(listingId).update({
            isPromoted: true,
            promotedPlan: planId,
            promotedAt: admin.firestore.FieldValue.serverTimestamp(),
            visibility: true,
            paymentStatus: 'completed'
        });
    } else if (type === 'service' && listingId) {
        await db.collection("service_listings").doc(listingId).update({
            isPromoted: true,
            promotedPlan: planId,
            promotedAt: admin.firestore.FieldValue.serverTimestamp(),
            visibility: true,
            paymentStatus: 'completed'
        });
    } else if (type === 'room' && listingId) {
        await db.collection("room_listings").doc(listingId).update({
            isPromoted: true,
            promotedPlan: planId,
            promotedAt: admin.firestore.FieldValue.serverTimestamp(),
            visibility: true,
            paymentStatus: 'completed'
        });
    } else if (type === 'flatmate' && listingId) {
        await db.collection("roomRequests").doc(listingId).update({
            isPromoted: true,
            promotedPlan: planId,
            promotedAt: admin.firestore.FieldValue.serverTimestamp(),
            visibility: true,
            paymentStatus: 'completed'
        });
    } else if (type === 'subscription') {
        // Handle User Premium Subscription
        const userRef = db.collection("users").doc(userId);

        // Calculate expiry
        let daysToAdd = 30; // Default
        if (planId === 'express_hunt') daysToAdd = 7;
        else if (planId === 'prime_seeker') daysToAdd = 30;
        else if (planId === 'precision_pro') daysToAdd = 30;

        const now = new Date();
        const expiryDate = new Date(now.setDate(now.getDate() + daysToAdd));

        const newPlan = {
            name: planId === 'precision_pro' ? 'Precision Pro' :
                planId === 'prime_seeker' ? 'Prime Seeker' :
                    planId === 'express_hunt' ? 'Express Hunt' : planId,
            planId: planId,
            activatedAt: admin.firestore.Timestamp.now(),
            expiresAt: admin.firestore.Timestamp.fromDate(expiryDate),
            isActive: true
        };

        // Add to user's plans array (using arrayUnion to append)
        await userRef.update({
            plans: admin.firestore.FieldValue.arrayUnion(newPlan),
            isPremium: true // Simple flag for quick checks
        });
    }
}


// --- EXPORTED FUNCTIONS ---

/**
 * Creates a Razorpay Order with payment_orders collection for idempotency.
 * Callable Function.
 * Expected data: { planId: string, listingId: string, type: 'hostel'|'service'|'subscription' }
 */
exports.createPaymentOrder = onCall({
    maxInstances: 10,
    secrets: [RAZORPAY_KEY_SECRET]
}, async (request) => {
    if (!request.auth) {
        throw new HttpsError("unauthenticated", "User must be logged in.");
    }

    const { planId, listingId, type } = request.data;
    const userId = request.auth.uid;

    if (!planId || !type) {
        throw new HttpsError("invalid-argument", "Missing planId or type.");
    }

    // 1. Fetch Price from Backend (Security Critical)
    let amountInPaise = 0;
    let currency = "INR";
    let planName = "";

    try {
        // Resolve the Firestore price document. Must match where the app
        // displays prices and where the admin "Change Prices" page writes:
        //   premium plans:  plan_prices/{planId}
        //   listing plans:  plan_prices/{service}/day_wise_prices/{duration}
        const PREMIUM_PLANS = ["express_hunt", "prime_seeker", "precision_pro"];
        const LISTING_SERVICE_DOC = {
            room: "list_room",
            flatmate: "room_request",
            hostel: "list_hostelpg",
            service: "list_service",
        };
        const DURATION_DOC = {
            "1Day": "1 day",
            "7Day": "7 days",
            "15Day": "15 days",
            "1Month": "1 month",
        };

        let priceDocPath = `feature_plans/${planId}`; // legacy default
        if (PREMIUM_PLANS.includes(planId) &&
            (type === "subscription" || PREMIUM_PLANS.includes(type))) {
            priceDocPath = `plan_prices/${planId}`;
        } else if (LISTING_SERVICE_DOC[type] && DURATION_DOC[planId]) {
            priceDocPath =
                `plan_prices/${LISTING_SERVICE_DOC[type]}/day_wise_prices/${DURATION_DOC[planId]}`;
        }

        const planDoc = await db.doc(priceDocPath).get();

        if (planDoc.exists) {
            const planData = planDoc.data();
            // Same field order as the app (PremiumPlansPage / listing forms).
            const actual = Number(planData.actual_price ?? planData.amount ?? planData.price);
            const discounted = Number(planData.discounted_price);
            let price = actual;
            if (Number.isFinite(discounted) && discounted > 0 &&
                (!Number.isFinite(actual) || discounted < actual)) {
                price = discounted;
            }
            if (!Number.isFinite(price) || price <= 0) {
                throw new HttpsError("failed-precondition",
                    `Price not configured for ${priceDocPath}.`);
            }

            amountInPaise = Math.round(price * 100); // Convert to paise
            planName = planData.name || planId;
            logger.info("Resolved plan price", { priceDocPath, amountInPaise });
        } else {
            // Updated Fallbacks
            if (planId === 'premium_199') { amountInPaise = 19900; planName = 'Premium Plan'; }
            else if (planId === 'boost_99') { amountInPaise = 9900; planName = 'Listing Boost'; }
            else if (planId === '1Day') { amountInPaise = 2900; planName = '1 Day Listing'; }
            else if (planId === '7Day') { amountInPaise = 14900; planName = '7 Days Listing'; }
            else if (planId === '15Day') { amountInPaise = 24900; planName = '15 Days Listing'; }
            else if (planId === '1Month') { amountInPaise = 39900; planName = '30 Days Listing'; }
            else if (planId === 'express_hunt') { amountInPaise = 2900; planName = 'Express Hunt'; }
            else if (planId === 'prime_seeker') { amountInPaise = 4900; planName = 'Prime Seeker'; }
            else if (planId === 'precision_pro') { amountInPaise = 9900; planName = 'Precision Pro'; }
            else if (planId === 'Basic') { amountInPaise = 49900; planName = 'Basic Plan'; }
            else if (planId === 'Standard') { amountInPaise = 89900; planName = 'Standard Plan'; }
            else if (planId === 'Premium') { amountInPaise = 149900; planName = 'Premium Plan'; }
            else if (planId === '1MonthService') { amountInPaise = 19900; planName = '1 Month Service'; }
            else if (planId === '3MonthService') { amountInPaise = 49900; planName = '3 Month Service'; }
            else if (planId === '6MonthService') { amountInPaise = 89900; planName = '6 Month Service'; }
             else {
                throw new HttpsError("not-found", `Invalid plan ID: ${planId}. Plan not found in database and no fallback available.`);
            }
        }

        // 2. CREATE PAYMENT_ORDERS DOCUMENT FIRST (NEW - Idempotent Foundation)
        const orderDocRef = await db.collection('payment_orders').add({
            userId: userId,
            type: type,
            planId: planId,
            listingId: listingId || null,
            amount: amountInPaise,
            currency: currency,
            status: PAYMENT_STATUS.PENDING,
            fulfillmentStatus: FULFILLMENT_STATUS.NOT_STARTED,
            fulfillmentAttempts: 0,
            fulfillmentErrors: [],
            webhookEvents: [],
            createdAt: admin.firestore.FieldValue.serverTimestamp(),
            metadata: {
                planName: planName
            }
        });

        logger.info("Payment order created", { orderDocId: orderDocRef.id, userId, type, planId });

        // 3. Initialize Razorpay using Secrets
        const key_id = getRazorpayKeyId();
        const key_secret = getRazorpayKeySecret();

        if (!key_id || !key_secret) {
            const missing = [];
            if (!key_id) missing.push("RAZORPAY_KEY_ID");
            if (!key_secret) missing.push("RAZORPAY_KEY_SECRET");
            throw new HttpsError(
                "internal",
                `Payment configuration missing on server (${missing.join(", ")} not set). Please set the secrets via Firebase CLI or Cloud Secret Manager.`
            );
        }

        logger.info("Initializing Razorpay client", {
            keyId: key_id,
            secretLength: key_secret.length,
            secretMasked: key_secret.substring(0, 4) + "..." + key_secret.substring(key_secret.length - 3),
        });

        const razorpay = new Razorpay({ key_id, key_secret });

        // 4. Create Razorpay Order
        const options = {
            amount: amountInPaise,
            currency: currency,
            receipt: `rcpt_${userId.substring(0, 15)}_${Date.now()}`,
            notes: {
                userId: userId,
                listingId: listingId || 'none',
                planId: planId,
                type: type,
                orderDocId: orderDocRef.id  // Link back to payment_orders
            }
        };

        const order = await razorpay.orders.create(options);

        // 5. Update payment_orders with Razorpay order ID
        await orderDocRef.update({
            razorpayOrderId: order.id
        });

        // 6. Log Transaction in Firestore (Legacy - for audit)
        await db.collection("transactions").add({
            orderId: order.id,
            userId: userId,
            amount: amountInPaise,
            currency: currency,
            status: 'created',
            type: type,
            listingId: listingId || null,
            planId: planId,
            createdAt: admin.firestore.FieldValue.serverTimestamp(),
        });

        // 7. Return BOTH orderDocId (for polling) and Razorpay orderId
        return {
            orderDocId: orderDocRef.id,  // NEW - for client polling
            orderId: order.id,            // Razorpay order ID
            amount: amountInPaise,
            currency: currency,
            keyId: key_id,
        };

    } catch (error) {
        logger.error("Create Order Error", { error, planId, type, amountInPaise });
        if (error.code && error.message && error.code !== 'internal') {
            throw error;
        }
        const errorDetails = error.error ? JSON.stringify(error.error) : error.message;
        throw new HttpsError("internal", `Unable to create order. Details: ${errorDetails}`, error);
    }
});

/**
 * Verifies Razorpay Payment Signature - V2 with payment_orders support.
 * Callable Function.
 * Expected data: { orderId: string, paymentId: string, signature: string }
 */
exports.verifyPaymentSignature = onCall({
    maxInstances: 10,
    secrets: [RAZORPAY_KEY_SECRET]
}, async (request) => {
    if (!request.auth) {
        throw new HttpsError("unauthenticated", "User must be logged in.");
    }

    const { orderId, paymentId, signature } = request.data;

    if (!orderId || !paymentId || !signature) {
        throw new HttpsError("invalid-argument", "Missing verification details.");
    }

    try {
        const key_secret = getRazorpayKeySecret();

        if (!key_secret) {
            throw new HttpsError("internal", "Server configuration error (RAZORPAY_KEY_SECRET not set).");
        }

        // 1. Reconstruct HMAC
        const hmac = crypto.createHmac('sha256', key_secret);
        hmac.update(orderId + "|" + paymentId);
        const generatedSignature = hmac.digest('hex');

        // 2. Compare Signatures
        if (generatedSignature === signature) {
            // Signature valid!

            // 3. Find payment_orders by razorpayOrderId
            const orderQuery = await db.collection('payment_orders')
                .where('razorpayOrderId', '==', orderId)
                .limit(1)
                .get();

            if (orderQuery.empty) {
                // Fallback to legacy transactions for backward compatibility
                logger.warn("Order not found in payment_orders, checking transactions", { orderId });
                const txnQuery = await db.collection("transactions").where("orderId", "==", orderId).limit(1).get();

                if (!txnQuery.empty) {
                    const txnDoc = txnQuery.docs[0];
                    await txnDoc.ref.update({
                        status: 'verified',
                        paymentId: paymentId,
                        signature: signature,
                        verifiedAt: admin.firestore.FieldValue.serverTimestamp()
                    });

                    const txnData = txnDoc.data();
                    await fulfillPurchase(txnData);

                    return { success: true, status: 'verified_legacy' };
                } else {
                    throw new HttpsError("not-found", "Order not found in payment_orders or transactions");
                }
            }

            const orderRef = orderQuery.docs[0].ref;
            const orderDocId = orderQuery.docs[0].id;

            // 4. ATOMIC TRANSACTION for idempotency (same as webhook)
            let shouldFulfill = false;
            await db.runTransaction(async (transaction) => {
                const orderData = (await transaction.get(orderRef)).data();

                // IDEMPOTENT: If already completed, skip
                if (orderData.status === PAYMENT_STATUS.COMPLETED) {
                    logger.info("Order already completed via webhook", { orderDocId });
                    return; // Exit transaction
                }

                // Update to processing
                transaction.update(orderRef, {
                    status: PAYMENT_STATUS.PROCESSING,
                    razorpayPaymentId: paymentId,
                    razorpaySignature: signature,
                    paidAt: admin.firestore.FieldValue.serverTimestamp(),
                    verifiedViaClient: true
                });

                shouldFulfill = true;
            });

            // 5. Fulfill purchase (OUTSIDE transaction)
            if (shouldFulfill) {
                try {
                    await fulfillPurchaseIdempotent(orderDocId);
                    logger.info("Client verification fulfilled successfully", { orderDocId });
                } catch (error) {
                    logger.error("Fulfillment failed after client verification", { orderDocId, error: error.message });

                    // Mark as failed - retry job will pick it up
                    await orderRef.update({
                        status: PAYMENT_STATUS.FAILED
                    });

                    throw new HttpsError("internal", "Payment verified but fulfillment failed. Will retry automatically.");
                }
            }

            return { success: true, status: 'completed' };

        } else {
            throw new HttpsError("permission-denied", "Signature verification failed.");
        }

    } catch (error) {
        logger.error("Verification Error", { error: error.message });
        if (error.code && error.message) {
            throw error;
        }
        throw new HttpsError("internal", "Verification failed.", error.message);
    }
});

/**
 * Handles Razorpay Webhooks with PROPER signature verification and idempotency.
 * HTTPS Request Function.
 */
exports.handleRazorpayWebhookV2 = onRequest({
    secrets: [RAZORPAY_WEBHOOK_SECRET],
}, async (req, res) => {
    try {
        const secret = getRazorpayWebhookSecret();
        if (!secret) {
            logger.error("Webhook secret missing (RAZORPAY_WEBHOOK_SECRET not set)");
            return res.status(500).send("Configuration error: Webhook secret not set");
        }

        // 1. VERIFY SIGNATURE (CRITICAL)
        const signature = req.headers["x-razorpay-signature"];
        const webhookBody = JSON.stringify(req.body);

        const expectedSignature = crypto
            .createHmac("sha256", secret)
            .update(webhookBody)
            .digest("hex");

        if (expectedSignature !== signature) {
            logger.error("Invalid webhook signature", {
                expected: expectedSignature.substring(0, 10) + "...",
                received: signature ? signature.substring(0, 10) + "..." : "none",
            });
            return res.status(401).send("Unauthorized - Invalid signature");
        }

        const event = req.body;
        logger.info("Webhook received", { event: event.event });

        if (event.event === "payment.captured") {
            const payment = event.payload.payment.entity;
            const razorpayOrderId = payment.order_id;
            const paymentId = payment.id;

            logger.info("Processing payment.captured", { razorpayOrderId, paymentId });

            // 2. Find payment_orders by razorpayOrderId
            const orderQuery = await db.collection("payment_orders")
                .where("razorpayOrderId", "==", razorpayOrderId)
                .limit(1)
                .get();

            if (orderQuery.empty) {
                logger.error("Order not found for webhook", { razorpayOrderId });
                return res.status(404).send("Order not found");
            }

            const orderDoc = orderQuery.docs[0];
            const orderRef = orderDoc.ref;
            const orderDocId = orderDoc.id;

            // 3. ATOMIC TRANSACTION for idempotency
            let shouldFulfill = false;
            await db.runTransaction(async (transaction) => {
                const orderData = (await transaction.get(orderRef)).data();

                // Log webhook event
                transaction.update(orderRef, {
                    webhookEvents: admin.firestore.FieldValue.arrayUnion({
                        event: "payment.captured",
                        timestamp: new Date().toISOString(),
                        paymentId: paymentId,
                    }),
                });

                // IDEMPOTENT: If already completed, skip
                if (orderData.status === PAYMENT_STATUS.COMPLETED) {
                    logger.info("Order already completed, skipping fulfillment", { orderDocId });
                    return; // Exit transaction
                }

                // If already processing or pending, update to processing
                if (orderData.status === PAYMENT_STATUS.PENDING) {
                    transaction.update(orderRef, {
                        status: PAYMENT_STATUS.PROCESSING,
                        razorpayPaymentId: paymentId,
                        paidAt: admin.firestore.FieldValue.serverTimestamp(),
                    });
                    shouldFulfill = true;
                }
            });

            // 4. Fulfill purchase (OUTSIDE transaction to avoid long locks)
            if (shouldFulfill) {
                try {
                    await fulfillPurchaseIdempotent(orderDocId);
                } catch (error) {
                    logger.error("Fulfillment failed, will retry", { orderDocId, error: error.message });
                    // Update status to failed (auto-retry will pick it up)
                    await orderRef.update({
                        status: PAYMENT_STATUS.FAILED,
                    });
                }
            }
        }

        res.json({ status: "ok" });
    } catch (error) {
        logger.error("Webhook Error", { error: error.message, stack: error.stack });
        res.status(500).send("Webhook processing failed");
    }
});

/**
 * Retry failed payment fulfillments (shared by scheduledMaintenance).
 * @return {Promise<{successCount: number, failCount: number, found: number}>}
 */
async function retryFailedFulfillmentsNow() {
    logger.info("Starting retry of failed fulfillments");

    const failedOrders = await db.collection("payment_orders")
        .where("status", "==", PAYMENT_STATUS.FAILED)
        .where("fulfillmentAttempts", "<", 3)
        .limit(10)
        .get();

    logger.info(`Found ${failedOrders.size} failed orders to retry`);

    let successCount = 0;
    let failCount = 0;

    for (const orderDoc of failedOrders.docs) {
        try {
            await fulfillPurchaseIdempotent(orderDoc.id);
            successCount++;
        } catch (error) {
            logger.error("Retry failed", { orderId: orderDoc.id, error: error.message });
            failCount++;

            const attempts = orderDoc.data().fulfillmentAttempts || 0;
            if (attempts >= 3) {
                await orderDoc.ref.update({
                    status: "permanently_failed",
                    notes: "Max retry attempts reached",
                });
            }
        }
    }

    const result = { successCount, failCount, found: failedOrders.size };
    logger.info("Retry completed", result);
    return result;
}

exports.retryFailedFulfillmentsNow = retryFailedFulfillmentsNow;

/**
 * Legacy Webhook Handler (Deprecated - Redirects to V2 logic if possible or keeps minimal)
 * kept for backward compatibility if old webhook URL is used.
 */
exports.handleRazorpayWebhook = onRequest({
    secrets: [RAZORPAY_WEBHOOK_SECRET]
}, async (req, res) => {
    // Forward to V2 logic internally to reusing code
    // Note: 'req' and 'res' are Express objects, we can just call V2 handler?
    // Cloud Functions v2 onRequest returns a function that takes req, res.
    // exports.handleRazorpayWebhookV2(req, res); // This might not work directly depending on wrapper.
    // Better to just replicate specific logic or warn.
    logger.warn("Legacy webhook triggered. Consider updating webhook URL to V2.");
     try {
        const secret = getRazorpayWebhookSecret();
        if (!secret) return res.status(500).send("Configuration error: Webhook secret not set");

        // SECURITY FIX: Verify webhook signature before processing
        const signature = req.headers['x-razorpay-signature'];
        const webhookBody = JSON.stringify(req.body);
        const expectedSignature = crypto
            .createHmac("sha256", secret)
            .update(webhookBody)
            .digest("hex");

        if (expectedSignature !== signature) {
            logger.error("Legacy webhook: Invalid signature");
            return res.status(401).send("Unauthorized - Invalid signature");
        }
         
        const event = req.body;
        if (event.event === 'payment.captured') {
             const payment = event.payload.payment.entity;
             const orderId = payment.order_id;
             // Check if it's a legacy transaction
             const txnQuery = await db.collection("transactions").where("orderId", "==", orderId).limit(1).get();
             if (!txnQuery.empty) {
                 const txnDoc = txnQuery.docs[0];
                 if (txnDoc.data().status !== 'verified') {
                    await txnDoc.ref.update({
                        status: 'captured_webhook',
                        paymentId: payment.id,
                        webhookReceivedAt: admin.firestore.FieldValue.serverTimestamp()
                    });
                    // BUGFIX: Re-read the document after update to get fresh data
                    // Previously passed stale pre-update data to fulfillPurchase
                    const updatedDoc = await txnDoc.ref.get();
                    await fulfillPurchase(updatedDoc.data());
                 }
             }
        }
        res.json({ status: 'ok' });
    } catch (error) {
        logger.error("Legacy Webhook Error", error);
        res.status(500).send("Webhook failed");
    }
});
