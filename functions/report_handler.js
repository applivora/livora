const { onCall } = require("firebase-functions/v2/https");
const admin = require("firebase-admin");
const logger = require("firebase-functions/logger");

const db = admin.firestore();

/**
 * Handle user report submission
 */
exports.reportContent = onCall({ maxInstances: 5 }, async (request) => {
    try {
        const userId = request.auth?.uid;
        if (!userId) {
            throw new Error("Authentication required");
        }

        const { itemType, itemId, reason, description } = request.data;

        // Validate input
        if (!itemType || !itemId || !reason) {
            throw new Error("Missing required fields: itemType, itemId, reason");
        }

        const validItemTypes = ['listing', 'user', 'message'];
        if (!validItemTypes.includes(itemType)) {
            throw new Error(`Invalid itemType. Must be one of: ${validItemTypes.join(', ')}`);
        }

        const validReasons = ['spam', 'inappropriate', 'scam', 'harassment', 'other'];
        if (!validReasons.includes(reason)) {
            throw new Error(`Invalid reason. Must be one of: ${validReasons.join(', ')}`);
        }

        // Create report
        const reportData = {
            itemType,
            itemId,
            reporterId: userId,
            reason,
            description: description || '',
            createdAt: admin.firestore.FieldValue.serverTimestamp(),
            status: 'pending', // pending, reviewed, resolved
            reviewedBy: null,
            reviewedAt: null,
            action: null, // action taken if any
        };

        // Check for duplicate reports
        const existingReports = await db
            .collection('reports')
            .where('reporterId', '==', userId)
            .where('itemId', '==', itemId)
            .where('status', '==', 'pending')
            .limit(1)
            .get();

        if (!existingReports.empty) {
            logger.info(`Duplicate report from ${userId} for ${itemId}`);
            return {
                success: true,
                message: 'You have already reported this item',
                reportId: existingReports.docs[0].id,
            };
        }

        // Save report
        const reportRef = await db.collection('reports').add(reportData);

        // Update report count on the item (for quick access)
        await _updateReportCount(itemType, itemId);

        logger.info(`Report created: ${reportRef.id} by ${userId} for ${itemType}:${itemId}`);

        return {
            success: true,
            message: 'Thank you for your report. We will review it shortly.',
            reportId: reportRef.id,
        };
    } catch (error) {
        logger.error("Error creating report:", error);
        throw new Error(`Failed to submit report: ${error.message}`);
    }
});

/**
 * Update report count on an item
 */
async function _updateReportCount(itemType, itemId) {
    try {
        let itemRef;

        if (itemType === 'listing') {
            itemRef = db.collection('listings').doc(itemId);
        } else if (itemType === 'user') {
            itemRef = db.collection('users').doc(itemId);
        } else {
            return; // Skip for other types
        }

        // Count pending reports
        const reportsSnapshot = await db
            .collection('reports')
            .where('itemId', '==', itemId)
            .where('status', '==', 'pending')
            .get();

        await itemRef.update({
            reportCount: reportsSnapshot.size,
            lastReportedAt: admin.firestore.FieldValue.serverTimestamp(),
        });
    } catch (error) {
        logger.error(`Error updating report count for ${itemId}:`, error);
        // Don't throw - report was created successfully
    }
}

/**
 * Get reports for moderation (admin only)
 */
exports.getReports = onCall({ maxInstances: 3 }, async (request) => {
    try {
        const userId = request.auth?.uid;
        if (!userId) {
            throw new Error("Authentication required");
        }

        // Check if user is admin
        const userDoc = await db.collection('users').doc(userId).get();
        if (!userDoc.exists || userDoc.data().accountStatus !== 'admin') {
            throw new Error("Admin access required");
        }

        const { status, limit = 50 } = request.data;

        let query = db.collection('reports').orderBy('createdAt', 'desc').limit(limit);

        if (status) {
            query = query.where('status', '==', status);
        }

        const snapshot = await query.get();
        const reports = snapshot.docs.map(doc => ({
            id: doc.id,
            ...doc.data(),
            createdAt: doc.data().createdAt?.toDate()?.toISOString() || null,
            reviewedAt: doc.data().reviewedAt?.toDate()?.toISOString() || null,
        }));

        return { success: true, reports };
    } catch (error) {
        logger.error("Error getting reports:", error);
        throw new Error(`Failed to get reports: ${error.message}`);
    }
});

module.exports = {
    reportContent: exports.reportContent,
    getReports: exports.getReports,
};
