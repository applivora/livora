-- ============================================================================
-- Livora Database Normalization - Migration V1: Normalized Schema (3NF/BCNF)
-- DBMS: PostgreSQL 14+
-- Target: Fully normalized relational schema with FKs, checks, & lookup tables
-- ============================================================================

CREATE EXTENSION IF NOT EXISTS "uuid-ossp";
CREATE EXTENSION IF NOT EXISTS "postgis";

-- ----------------------------------------------------------------------------
-- 1. LOOKUP / REFERENCE TABLES
-- ----------------------------------------------------------------------------

-- Cities reference table
CREATE TABLE IF NOT EXISTS cities (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    name VARCHAR(100) NOT NULL,
    state VARCHAR(100) NOT NULL DEFAULT 'Maharashtra',
    country VARCHAR(100) NOT NULL DEFAULT 'India',
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT uq_city_state UNIQUE (name, state)
);

-- Areas reference table
CREATE TABLE IF NOT EXISTS areas (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    city_id UUID NOT NULL REFERENCES cities(id) ON DELETE CASCADE,
    name VARCHAR(150) NOT NULL,
    pincode VARCHAR(10) CHECK (pincode ~ '^[1-9][0-9]{5}$'),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT uq_area_city UNIQUE (name, city_id)
);

-- Locations table (Normalized Geo-location data)
CREATE TABLE IF NOT EXISTS locations (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    area_id UUID REFERENCES areas(id) ON DELETE SET NULL,
    formatted_address TEXT NOT NULL,
    landmark TEXT,
    latitude DECIMAL(10, 8) CHECK (latitude BETWEEN -90 AND 90),
    longitude DECIMAL(11, 8) CHECK (longitude BETWEEN -180 AND 180),
    geohash VARCHAR(12),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- Facilities reference table
CREATE TABLE IF NOT EXISTS facilities (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    code VARCHAR(50) NOT NULL UNIQUE,
    name VARCHAR(100) NOT NULL,
    category VARCHAR(50) NOT NULL CHECK (category IN ('amenity', 'policy', 'service', 'security')),
    icon_name VARCHAR(50),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- Membership / Subscription Plans
CREATE TABLE IF NOT EXISTS plans (
    id VARCHAR(50) PRIMARY KEY,
    name VARCHAR(100) NOT NULL,
    duration_days INT NOT NULL CHECK (duration_days > 0),
    price DECIMAL(10, 2) NOT NULL CHECK (price >= 0),
    description TEXT,
    is_active BOOLEAN DEFAULT TRUE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- ----------------------------------------------------------------------------
-- 2. USER CORE SYSTEM
-- ----------------------------------------------------------------------------

CREATE TABLE IF NOT EXISTS users (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    auth_uid VARCHAR(128) NOT NULL UNIQUE,
    email VARCHAR(255) UNIQUE CHECK (email ~* '^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$'),
    phone VARCHAR(20) UNIQUE CHECK (phone ~ '^[6-9][0-9]{9}$'),
    full_name VARCHAR(150) NOT NULL,
    profile_image_url TEXT,
    account_status VARCHAR(20) NOT NULL DEFAULT 'active' CHECK (account_status IN ('active', 'suspended', 'admin', 'banned')),
    fcm_token TEXT,
    last_token_update TIMESTAMP WITH TIME ZONE,
    is_online BOOLEAN DEFAULT FALSE,
    current_chat_room_id UUID,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    deleted_at TIMESTAMP WITH TIME ZONE
);

-- ----------------------------------------------------------------------------
-- 3. UNIFIED LISTINGS ENTITY (3NF / BCNF)
-- ----------------------------------------------------------------------------

CREATE TABLE IF NOT EXISTS listings (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    location_id UUID NOT NULL REFERENCES locations(id) ON DELETE RESTRICT,
    title VARCHAR(100) NOT NULL CHECK (LENGTH(TRIM(title)) >= 5),
    description TEXT NOT NULL CHECK (LENGTH(TRIM(description)) >= 20),
    listing_type VARCHAR(20) NOT NULL CHECK (listing_type IN ('room', 'hostel', 'service', 'flatmate')),
    
    -- Normalized Financials
    price DECIMAL(10, 2) NOT NULL CHECK (price >= 100 AND price <= 1000000),
    deposit DECIMAL(10, 2) DEFAULT 0 CHECK (deposit >= 0),
    brokerage DECIMAL(10, 2) DEFAULT 0 CHECK (brokerage >= 0),
    currency VARCHAR(3) DEFAULT 'INR',
    
    -- Status & Lifecycle
    status VARCHAR(20) NOT NULL DEFAULT 'pending_payment' CHECK (status IN ('active', 'pending_payment', 'expired', 'archived', 'deleted')),
    is_visible BOOLEAN DEFAULT FALSE,
    is_free_trial BOOLEAN DEFAULT FALSE,
    views_count INT DEFAULT 0 CHECK (views_count >= 0),
    contacts_count INT DEFAULT 0 CHECK (contacts_count >= 0),
    
    -- Contact Details (Fallback if different from owner)
    contact_name VARCHAR(150),
    contact_phone VARCHAR(20) CHECK (contact_phone ~ '^[6-9][0-9]{9}$'),
    share_phone BOOLEAN DEFAULT TRUE,
    
    -- Audit & Timestamps
    expires_at TIMESTAMP WITH TIME ZONE NOT NULL,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    deleted_at TIMESTAMP WITH TIME ZONE
);

-- Listing Media (1NF normalization for photos)
CREATE TABLE IF NOT EXISTS listing_media (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    listing_id UUID NOT NULL REFERENCES listings(id) ON DELETE CASCADE,
    image_url TEXT NOT NULL,
    is_cover BOOLEAN DEFAULT FALSE,
    display_order INT DEFAULT 0,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- Listing Facilities Join Table (Many-to-Many normalized link)
CREATE TABLE IF NOT EXISTS listing_facilities (
    listing_id UUID NOT NULL REFERENCES listings(id) ON DELETE CASCADE,
    facility_id UUID NOT NULL REFERENCES facilities(id) ON DELETE CASCADE,
    PRIMARY KEY (listing_id, facility_id)
);

-- ----------------------------------------------------------------------------
-- 4. TYPE-SPECIFIC NORMALIZED EXTENSION TABLES
-- ----------------------------------------------------------------------------

-- Room-Specific Details
CREATE TABLE IF NOT EXISTS room_details (
    listing_id UUID PRIMARY KEY REFERENCES listings(id) ON DELETE CASCADE,
    room_type VARCHAR(50) NOT NULL CHECK (room_type IN ('private', 'shared', 'flat')),
    flat_size VARCHAR(20) CHECK (flat_size IN ('1rk', '1bhk', '2bhk', '3bhk', '4bhk+')),
    furnishing VARCHAR(30) CHECK (furnishing IN ('unfurnished', 'semi_furnished', 'fully_furnished')),
    has_attached_bathroom BOOLEAN DEFAULT FALSE,
    current_flatmates INT DEFAULT 0 CHECK (current_flatmates >= 0),
    max_flatmates INT DEFAULT 1 CHECK (max_flatmates >= 1),
    available_from DATE,
    preferred_gender VARCHAR(20) DEFAULT 'any' CHECK (preferred_gender IN ('any', 'male', 'female')),
    preferred_occupation VARCHAR(50) DEFAULT 'any',
    food_preference VARCHAR(30) DEFAULT 'any',
    smoking_policy VARCHAR(20) DEFAULT 'not_allowed',
    drinking_policy VARCHAR(20) DEFAULT 'not_allowed',
    pets_policy VARCHAR(20) DEFAULT 'not_allowed',
    guests_policy VARCHAR(20) DEFAULT 'allowed'
);

-- Hostel-Specific Details
CREATE TABLE IF NOT EXISTS hostel_details (
    listing_id UUID PRIMARY KEY REFERENCES listings(id) ON DELETE CASCADE,
    hostel_for VARCHAR(20) NOT NULL CHECK (hostel_for IN ('boys', 'girls', 'coed')),
    hostel_type VARCHAR(50) DEFAULT 'standard',
    minimum_stay_months INT DEFAULT 1 CHECK (minimum_stay_months >= 0),
    booking_mode VARCHAR(50) DEFAULT 'instant',
    food_included BOOLEAN DEFAULT FALSE,
    food_type VARCHAR(50),
    has_entry_timings BOOLEAN DEFAULT FALSE,
    entry_time VARCHAR(20),
    special_features TEXT
);

-- Service-Specific Details
CREATE TABLE IF NOT EXISTS service_details (
    listing_id UUID PRIMARY KEY REFERENCES listings(id) ON DELETE CASCADE,
    service_type VARCHAR(50) NOT NULL CHECK (service_type IN ('pg', 'hostel', 'mess', 'brokerage', 'laundry', 'cleaning', 'other')),
    availability VARCHAR(50) DEFAULT 'full_time',
    food_type VARCHAR(50),
    has_home_delivery BOOLEAN DEFAULT FALSE,
    has_tiffin_service BOOLEAN DEFAULT FALSE,
    seating_capacity INT DEFAULT 0,
    years_of_experience INT DEFAULT 0
);

-- ----------------------------------------------------------------------------
-- 5. PAYMENT & SUBSCRIPTION SYSTEM
-- ----------------------------------------------------------------------------

CREATE TABLE IF NOT EXISTS payment_orders (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    order_id VARCHAR(100) NOT NULL UNIQUE,
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    listing_id UUID REFERENCES listings(id) ON DELETE SET NULL,
    plan_id VARCHAR(50) NOT NULL REFERENCES plans(id) ON DELETE RESTRICT,
    amount DECIMAL(10, 2) NOT NULL CHECK (amount >= 0),
    currency VARCHAR(3) DEFAULT 'INR',
    status VARCHAR(30) NOT NULL DEFAULT 'created' CHECK (status IN ('created', 'attempted', 'paid', 'failed', 'refunded')),
    razorpay_payment_id VARCHAR(100),
    razorpay_signature VARCHAR(255),
    error_message TEXT,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS subscriptions (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    listing_id UUID REFERENCES listings(id) ON DELETE SET NULL,
    plan_id VARCHAR(50) NOT NULL REFERENCES plans(id) ON DELETE RESTRICT,
    order_id UUID REFERENCES payment_orders(id) ON DELETE SET NULL,
    status VARCHAR(20) NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'expired', 'cancelled')),
    starts_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP,
    expires_at TIMESTAMP WITH TIME ZONE NOT NULL,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS transactions (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    payment_order_id UUID NOT NULL REFERENCES payment_orders(id) ON DELETE RESTRICT,
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    amount DECIMAL(10, 2) NOT NULL CHECK (amount >= 0),
    currency VARCHAR(3) DEFAULT 'INR',
    type VARCHAR(30) NOT NULL CHECK (type IN ('listing_subscription', 'plan_upgrade', 'refund')),
    status VARCHAR(20) NOT NULL DEFAULT 'completed',
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- ----------------------------------------------------------------------------
-- 6. MESSAGING & CHAT SYSTEM
-- ----------------------------------------------------------------------------

CREATE TABLE IF NOT EXISTS chat_rooms (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    listing_id UUID REFERENCES listings(id) ON DELETE SET NULL,
    last_message_text TEXT,
    last_message_at TIMESTAMP WITH TIME ZONE,
    last_sender_id UUID REFERENCES users(id) ON DELETE SET NULL,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS chat_participants (
    chat_room_id UUID NOT NULL REFERENCES chat_rooms(id) ON DELETE CASCADE,
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    joined_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    is_archived BOOLEAN DEFAULT FALSE,
    PRIMARY KEY (chat_room_id, user_id)
);

CREATE TABLE IF NOT EXISTS chat_messages (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    chat_room_id UUID NOT NULL REFERENCES chat_rooms(id) ON DELETE CASCADE,
    sender_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    receiver_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    content TEXT NOT NULL,
    is_read BOOLEAN DEFAULT FALSE,
    sent_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- ----------------------------------------------------------------------------
-- 7. MODERATION, AUDIT, & REPORTS
-- ----------------------------------------------------------------------------

CREATE TABLE IF NOT EXISTS reports (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    reporter_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    target_type VARCHAR(30) NOT NULL CHECK (target_type IN ('listing', 'user', 'message')),
    target_id UUID NOT NULL,
    reason VARCHAR(50) NOT NULL CHECK (reason IN ('spam', 'inappropriate', 'scam', 'harassment', 'other')),
    description VARCHAR(500),
    status VARCHAR(20) DEFAULT 'pending' CHECK (status IN ('pending', 'reviewed', 'resolved', 'dismissed')),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    resolved_at TIMESTAMP WITH TIME ZONE,
    resolved_by UUID REFERENCES users(id) ON DELETE SET NULL
);

CREATE TABLE IF NOT EXISTS admin_audit_logs (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    admin_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    action VARCHAR(100) NOT NULL,
    target_entity VARCHAR(50) NOT NULL,
    target_id VARCHAR(100) NOT NULL,
    payload JSONB,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- ----------------------------------------------------------------------------
-- 8. AUTOMATED TIMESTAMP UPDATE TRIGGER
-- ----------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = CURRENT_TIMESTAMP;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER update_users_updated_at BEFORE UPDATE ON users FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();
CREATE TRIGGER update_listings_updated_at BEFORE UPDATE ON listings FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();
CREATE TRIGGER update_payment_orders_updated_at BEFORE UPDATE ON payment_orders FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();
CREATE TRIGGER update_chat_rooms_updated_at BEFORE UPDATE ON chat_rooms FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();
