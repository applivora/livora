/**
 * In-memory cache for Cloud Functions
 * Reduces duplicate Firestore reads within function executions
 */
class FunctionCache {
    constructor() {
        this.cache = new Map();
        this.maxSize = 100; // LRU limit
        this.defaultTTL = 5 * 60 * 1000; // 5 minutes
    }

    /**
     * Get value from cache
     * @param {string} key - Cache key
     * @returns {any|null} - Cached value or null
     */
    get(key) {
        const entry = this.cache.get(key);
        if (!entry) {
            return null;
        }

        // Check if expired
        if (Date.now() > entry.expiresAt) {
            this.cache.delete(key);
            return null;
        }

        return entry.value;
    }

    /**
     * Set value in cache
     * @param {string} key - Cache key
     * @param {any} value - Value to cache
     * @param {number} ttl - TTL in milliseconds (optional)
     */
    set(key, value, ttl = this.defaultTTL) {
        // LRU eviction if cache is full
        if (this.cache.size >= this.maxSize) {
            const firstKey = this.cache.keys().next().value;
            this.cache.delete(firstKey);
        }

        this.cache.set(key, {
            value: value,
            expiresAt: Date.now() + ttl,
        });
    }

    /**
     * Cache a Firestore user document
     * @param {string} userId - User ID
     * @param {object} userData - User data
     */
    cacheUser(userId, userData) {
        this.set(`user:${userId}`, userData, 5 * 60 * 1000); // 5 min TTL
    }

    /**
     * Get cached user
     * @param {string} userId - User ID
     * @returns {object|null} - User data or null
     */
    getUser(userId) {
        return this.get(`user:${userId}`);
    }

    /**
     * Cache a listing document
     * @param {string} listingId - Listing ID
     * @param {object} listingData - Listing data
     */
    cacheListing(listingId, listingData) {
        this.set(`listing:${listingId}`, listingData, 3 * 60 * 1000); // 3 min TTL
    }

    /**
     * Get cached listing
     * @param {string} listingId - Listing ID
     * @returns {object|null} - Listing data or null
     */
    getListing(listingId) {
        return this.get(`listing:${listingId}`);
    }

    /**
     * Clear all cache
     */
    clear() {
        this.cache.clear();
    }

    /**
     * Clear expired entries
     */
    clearExpired() {
        const now = Date.now();
        for (const [key, entry] of this.cache.entries()) {
            if (now > entry.expiresAt) {
                this.cache.delete(key);
            }
        }
    }

    /**
     * Get cache statistics
     * @returns {object} - Cache stats
     */
    getStats() {
        return {
            size: this.cache.size,
            maxSize: this.maxSize,
            defaultTTL: this.defaultTTL,
        };
    }
}

// Export singleton instance
// Note: Cache cleanup happens lazily in get() via TTL checks.
// No setInterval needed — it would keep Cloud Function containers alive unnecessarily.
const functionCache = new FunctionCache();

module.exports = functionCache;

