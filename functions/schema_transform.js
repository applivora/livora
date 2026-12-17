/**
 * Phase 3: Schema Transformation Utilities
 * Helper functions to transform old schema to unified listings collection
 */

const admin = require("firebase-admin");

/**
 * Transform room listing data to unified schema
 */
function transformRoomListing(data, listingId, userId) {
    return {
        listingId: listingId,
        userId: userId,
        type: "room",

        // Core fields
        title: data.title || "",
        description: data.description || "",

        // Location (normalized)
        location: {
            city: data.city || "",
            area: data.area || data.location || "",
            state: "Maharashtra", // Default, should come from data
            country: "India",
            formatted: data.location || "",
            latitude: data.latitude || 0,
            longitude: data.longitude || 0,
            geohash: "" // TODO: Calculate geohash
        },

        // Pricing (normalized to numbers)
        pricing: {
            amount: parseInt(data.rent) || 0,
            deposit: parseInt(data.deposit) || 0,
            brokerage: parseInt(data.brokerage) || 0,
            currency: "INR"
        },

        // Media
        media: {
            coverImage: data.firstPhoto || data.uploadedPhotos?.[0] || "",
            images: Object.values(data.uploadedPhotos || {}).filter(url => url)
        },

        // Lifecycle
        status: data.paymentStatus === "completed" ? "active" : "pending_payment",
        visibility: data.visibility || false,
        createdAt: data.createdAt || admin.firestore.FieldValue.serverTimestamp(),
        updatedAt: admin.firestore.FieldValue.serverTimestamp(),
        expiresAt: data.expiryDate || admin.firestore.Timestamp.fromDate(new Date(Date.now() + 24 * 60 * 60 * 1000)),

        // Payment info
        payment: {
            planId: data.selectedPlan || "1_day",
            orderId: data.orderId || "",
            amountPaid: 0,
            paidAt: data.paymentStatus === "completed" ? admin.firestore.FieldValue.serverTimestamp() : null
        },

        // Type-specific data
        typeData: {
            roomType: data.roomType || "private",
            flatSize: data.flatSize || "1bhk",
            furnishing: data.furnishing || "unfurnished",
            amenities: data.facilities || [],
            availableFrom: data.availableFromDate ? admin.firestore.Timestamp.fromDate(new Date(data.availableFromDate)) : null,
            hasAttachedBathroom: data.hasAttachedBathroom || false,
            currentFlatmates: data.currentFlatmates || 0,
            maxFlatmates: data.maxFlatmates || 1,
            preferences: {
                gender: data.lookingFor || "any",
                occupation: data.occupation || "any",
                foodPreference: data.foodPreference || "any",
                smoking: data.smokingPolicy === "allowed",
                drinking: data.drinkingPolicy === "allowed",
                pets: data.petsPolicy === "allowed",
                guests: data.guestsPolicy === "allowed"
            }
        },

        // Stats
        stats: {
            views: 0,
            contacts: 0,
            lastViewedAt: null
        },

        // Contact info
        contact: {
            phone: data.contact || "",
            sharePhone: data.sharePhoneNumber || false,
            name: data.name || ""
        }
    };
}

/**
 * Transform service listing data to unified schema
 */
function transformServiceListing(data, listingId, userId) {
    return {
        listingId: listingId,
        userId: userId,
        type: "service",

        title: data.title || "",
        description: data.description || "",

        location: {
            city: data.city || "",
            area: data.area || data.location || "",
            state: "Maharashtra",
            country: "India",
            formatted: data.location || "",
            latitude: data.latitude || 0,
            longitude: data.longitude || 0,
            geohash: ""
        },

        pricing: {
            amount: parseInt(data.pricing || data.charges || data.monthlyPrice) || 0,
            currency: "INR"
        },

        media: {
            coverImage: data.firstPhoto || data.uploadedPhotos?.[0] || "",
            images: Object.values(data.uploadedPhotos || {}).filter(url => url)
        },

        status: data.paymentStatus === "completed" ? "active" : "pending_payment",
        visibility: data.visibility || false,
        createdAt: data.createdAt || admin.firestore.FieldValue.serverTimestamp(),
        updatedAt: admin.firestore.FieldValue.serverTimestamp(),
        expiresAt: data.expiryDate || admin.firestore.Timestamp.fromDate(new Date(Date.now() + 24 * 60 * 60 * 1000)),

        payment: {
            planId: data.selectedPlan || "15_days",
            orderId: data.orderId || "",
            amountPaid: 0,
            paidAt: data.paymentStatus === "completed" ? admin.firestore.FieldValue.serverTimestamp() : null
        },

        typeData: {
            serviceType: data.serviceType || "other",
            availability: data.availability || "full_time",
            // Type-specific fields based on serviceType
            ...extractServiceSpecificData(data)
        },

        stats: {
            views: 0,
            contacts: 0
        },

        contact: {
            phone: data.contact || "",
            sharePhone: data.sharePhoneNumber || false,
            name: data.name || ""
        }
    };
}

function extractServiceSpecificData(data) {
    const serviceType = data.serviceType;
    const specific = {};

    if (serviceType === "pg" || serviceType === "hostel") {
        specific.accommodationType = data.accommodationType;
        specific.facilities = data.facilities || [];
        specific.foodIncluded = data.foodIncluded || false;
    } else if (serviceType === "mess") {
        specific.foodType = data.foodType;
        specific.mealTimings = data.mealTimings || [];
        specific.hasHomeDelivery = data.hasHomeDelivery || false;
        specific.hasTiffinService = data.hasTiffinService || false;
        specific.seatingCapacity = data.seatingCapacity || 0;
    } else if (serviceType === "brokerage") {
        specific.servicesOffered = data.servicesOffered || [];
        specific.yearsOfExperience = data.yearsOfExperience || 0;
    }

    return specific;
}

module.exports = {
    transformRoomListing,
    transformServiceListing,
};
