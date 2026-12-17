const logger = require("firebase-functions/logger");

/**
 * Validation rules for listings
 */
const VALIDATION_RULES = {
    price: {
        min: 100,
        max: 1000000,
    },
    title: {
        minLength: 5,
        maxLength: 100,
    },
    description: {
        minLength: 20,
        maxLength: 2000,
    },
    phone: {
        pattern: /^[6-9]\d{9}$/,  // Indian mobile number
    },
};

/**
 * Validate listing data
 * @param {object} listingData - Listing data to validate
 * @returns {{valid: boolean, errors: string[]}}
 */
function validateListing(listingData) {
    const errors = [];

    // Price validation
    if (listingData.rent || listingData.price) {
        const price = listingData.rent || listingData.price;
        if (price < VALIDATION_RULES.price.min) {
            errors.push(`Price must be at least ₹${VALIDATION_RULES.price.min}`);
        }
        if (price > VALIDATION_RULES.price.max) {
            errors.push(`Price cannot exceed ₹${VALIDATION_RULES.price.max}`);
        }
    }

    // Title validation
    if (listingData.title) {
        const titleLength = listingData.title.trim().length;
        if (titleLength < VALIDATION_RULES.title.minLength) {
            errors.push(`Title must be at least ${VALIDATION_RULES.title.minLength} characters`);
        }
        if (titleLength > VALIDATION_RULES.title.maxLength) {
            errors.push(`Title cannot exceed ${VALIDATION_RULES.title.maxLength} characters`);
        }
    } else {
        errors.push("Title is required");
    }

    // Description validation
    if (listingData.description) {
        const descLength = listingData.description.trim().length;
        if (descLength < VALIDATION_RULES.description.minLength) {
            errors.push(`Description must be at least ${VALIDATION_RULES.description.minLength} characters`);
        }
        if (descLength > VALIDATION_RULES.description.maxLength) {
            errors.push(`Description cannot exceed ${VALIDATION_RULES.description.maxLength} characters`);
        }
    } else {
        errors.push("Description is required");
    }

    // Phone validation (if provided)
    if (listingData.phone && !VALIDATION_RULES.phone.pattern.test(listingData.phone)) {
        errors.push("Invalid phone number. Must be a 10-digit Indian mobile number");
    }

    // Type validation
    if (!['room', 'hostel', 'service', 'flatmate'].includes(listingData.type)) {
        errors.push("Invalid listing type");
    }

    // Location validation
    if (!listingData.location || listingData.location.trim().length === 0) {
        errors.push("Location is required");
    }

    return {
        valid: errors.length === 0,
        errors: errors,
    };
}

/**
 * Validate user input (generic)
 * @param {string} text - Text to validate
 * @param {object} rules - Validation rules {minLength, maxLength, pattern}
 * @returns {{valid: boolean, error: string|null}}
 */
function validateText(text, rules = {}) {
    if (rules.required && (!text || text.trim().length === 0)) {
        return { valid: false, error: "This field is required" };
    }

    if (!text) return { valid: true, error: null };

    const trimmed = text.trim();

    if (rules.minLength && trimmed.length < rules.minLength) {
        return { valid: false, error: `Minimum length is ${rules.minLength} characters` };
    }

    if (rules.maxLength && trimmed.length > rules.maxLength) {
        return { valid: false, error: `Maximum length is ${rules.maxLength} characters` };
    }

    if (rules.pattern && !rules.pattern.test(trimmed)) {
        return { valid: false, error: rules.errorMessage || "Invalid format" };
    }

    return { valid: true, error: null };
}

/**
 * Validate email format
 * @param {string} email - Email to validate
 * @returns {boolean}
 */
function validateEmail(email) {
    const emailPattern = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;
    return emailPattern.test(email);
}

/**
 * Validate phone number (Indian)
 * @param {string} phone - Phone number to validate
 * @returns {boolean}
 */
function validatePhone(phone) {
    return VALIDATION_RULES.phone.pattern.test(phone);
}

/**
 * Sanitize user input (remove dangerous content)
 * @param {string} text - Text to sanitize
 * @returns {string}
 */
function sanitizeText(text) {
    if (!text) return "";

    // Remove HTML tags
    let sanitized = text.replace(/<[^>]*>/g, "");

    // Remove potentially dangerous characters
    sanitized = sanitized.replace(/[<>\"']/g, "");

    return sanitized.trim();
}

module.exports = {
    validateListing,
    validateText,
    validateEmail,
    validatePhone,
    sanitizeText,
    VALIDATION_RULES,
};
