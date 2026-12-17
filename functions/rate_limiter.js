const admin = require("firebase-admin");
const logger = require("firebase-functions/logger");

const db = admin.firestore();

/**
 * Rate limit configuration
 */
const RATE_LIMITS = {
    listings: { limit: 5, windowHours: 24 },
    subscriptions: { limit: 5, windowHours: 24 * 30 }, // 30 days
    messages: { limit: 50, windowHours: 1 },
};

/**
 * Check if user has exceeded rate limit
 * @param {string} userId - User ID
 * @param {string} action - Action type (listings, subscriptions, messages)
 * @returns {Promise<{allowed: boolean, remaining: number, resetAt: Date}>}
 */
async function checkRateLimit(userId, action) {
    try {
        const config = RATE_LIMITS[action];
        if (!config) {
            throw new Error(`Unknown action: ${action}`);
        }

        const userLimitRef = db.collection("rate_limits").doc(userId);

        // Use transaction to prevent race conditions where concurrent requests
        // could both read the same count and both pass the limit check
        const result = await db.runTransaction(async (transaction) => {
            const doc = await transaction.get(userLimitRef);

            const now = new Date();
            const resetWindow = new Date(now.getTime() + config.windowHours * 60 * 60 * 1000);

            let data = doc.exists ? doc.data() : {};
            let actionData = data[action];

            // Initialize or reset if window expired
            if (!actionData || !actionData.resetAt || new Date(actionData.resetAt.toDate()) < now) {
                actionData = {
                    count: 0,
                    resetAt: admin.firestore.Timestamp.fromDate(resetWindow),
                    limit: config.limit,
                };
            }

            // Check if limit exceeded
            if (actionData.count >= config.limit) {
                return {
                    allowed: false,
                    remaining: 0,
                    resetAt: actionData.resetAt.toDate().toISOString(),
                    limit: config.limit,
                };
            }

            // Increment count atomically within the transaction
            actionData.count += 1;
            data[action] = actionData;

            transaction.set(userLimitRef, data, { merge: true });

            return {
                allowed: true,
                remaining: config.limit - actionData.count,
                resetAt: actionData.resetAt.toDate().toISOString(),
                limit: config.limit,
            };
        });

        return result;
    } catch (error) {
        logger.error(`Rate limit check failed for ${userId}:`, error);
        // Fail open - allow request if rate limit check fails
        return { allowed: true, remaining: -1, resetAt: new Date().toISOString(), limit: -1 };
    }
}

/**
 * Get current rate limit status without incrementing
 * @param {string} userId - User ID
 * @param {string} action - Action type
 * @returns {Promise<{count: number, remaining: number, resetAt: Date, limit: number}>}
 */
async function getRateLimitStatus(userId, action) {
    try {
        const config = RATE_LIMITS[action];
        if (!config) {
            throw new Error(`Unknown action: ${action}`);
        }

        const userLimitRef = db.collection("rate_limits").doc(userId);
        const doc = await userLimitRef.get();

        if (!doc.exists || !doc.data()[action]) {
            return {
                count: 0,
                remaining: config.limit,
                resetAt: new Date(Date.now() + config.windowHours * 60 * 60 * 1000).toISOString(),
                limit: config.limit,
            };
        }

        const actionData = doc.data()[action];
        const now = new Date();
        const resetAt = actionData.resetAt.toDate();

        // Check if window expired
        if (resetAt < now) {
            return {
                count: 0,
                remaining: config.limit,
                resetAt: new Date(Date.now() + config.windowHours * 60 * 60 * 1000).toISOString(),
                limit: config.limit,
            };
        }

        return {
            count: actionData.count,
            remaining: Math.max(0, config.limit - actionData.count),
            resetAt: resetAt.toISOString(),
            limit: config.limit,
        };
    } catch (error) {
        logger.error(`Get rate limit status failed for ${userId}:`, error);
        return { count: 0, remaining: -1, resetAt: new Date().toISOString(), limit: -1 };
    }
}

/**
 * Reset rate limit for a user (admin function)
 * @param {string} userId - User ID
 * @param {string} action - Action type (optional, resets all if not provided)
 */
async function resetRateLimit(userId, action = null) {
    try {
        const userLimitRef = db.collection("rate_limits").doc(userId);

        if (action) {
            // Reset specific action
            await userLimitRef.update({
                [action]: admin.firestore.FieldValue.delete(),
            });
            logger.info(`Reset rate limit for ${userId}: ${action}`);
        } else {
            // Reset all
            await userLimitRef.delete();
            logger.info(`Reset all rate limits for ${userId}`);
        }
    } catch (error) {
        logger.error(`Reset rate limit failed for ${userId}:`, error);
        throw error;
    }
}

module.exports = {
    checkRateLimit,
    getRateLimitStatus,
    resetRateLimit,
    RATE_LIMITS,
};
