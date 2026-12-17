-- ============================================================================
-- Livora Database Normalization - Migration V3: Indexing & Performance Tuning
-- DBMS: PostgreSQL 14+
-- Description: Composite indexes, partial indexes, GIST spatial index,
--              and performance optimization rules.
-- ============================================================================

-- 1. Optimized Composite Index for Active Public Listings Discovery
CREATE INDEX IF NOT EXISTS idx_listings_active_discovery 
ON listings (is_visible, status, created_at DESC) 
WHERE deleted_at IS NULL AND is_visible = TRUE AND status = 'active';

-- 2. Partial Index for Filtering Active Listings by Type & Price Range
CREATE INDEX IF NOT EXISTS idx_listings_type_price 
ON listings (listing_type, price, created_at DESC) 
WHERE is_visible = TRUE AND status = 'active';

-- 3. Geographic Spatial Index for Spatial Radius / Bounding Box Queries
CREATE INDEX IF NOT EXISTS idx_locations_lat_lng 
ON locations (latitude, longitude);

-- 4. Foreign Key Lookup Performance Indexes
CREATE INDEX IF NOT EXISTS idx_listings_user_id ON listings (user_id);
CREATE INDEX IF NOT EXISTS idx_listings_location_id ON listings (location_id);
CREATE INDEX IF NOT EXISTS idx_listing_media_listing_id ON listing_media (listing_id);
CREATE INDEX IF NOT EXISTS idx_room_details_listing_id ON room_details (listing_id);
CREATE INDEX IF NOT EXISTS idx_hostel_details_listing_id ON hostel_details (listing_id);
CREATE INDEX IF NOT EXISTS idx_service_details_listing_id ON service_details (listing_id);

-- 5. Chat System Query Optimization Indexes
CREATE INDEX IF NOT EXISTS idx_chat_messages_room_sent 
ON chat_messages (chat_room_id, sent_at DESC);

-- Partial Index for Unread Chat Messages Count
CREATE INDEX IF NOT EXISTS idx_chat_messages_unread 
ON chat_messages (receiver_id, is_read) 
WHERE is_read = FALSE;

-- Composite Index for User Chat Participant Lookup
CREATE INDEX IF NOT EXISTS idx_chat_participants_user 
ON chat_participants (user_id, joined_at DESC);

-- 6. Subscription & Payment Idempotency Indexes
CREATE INDEX IF NOT EXISTS idx_payment_orders_user_status 
ON payment_orders (user_id, status, created_at DESC);

CREATE INDEX IF NOT EXISTS idx_subscriptions_user_active 
ON subscriptions (user_id, status, expires_at DESC) 
WHERE status = 'active';

-- 7. Moderation Queue Index
CREATE INDEX IF NOT EXISTS idx_reports_status_target 
ON reports (status, target_type, created_at DESC);
