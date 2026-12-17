-- ============================================================================
-- Livora Database Normalization - Migration V2: Data Migration & Cleanup
-- DBMS: PostgreSQL 14+ / Data Ingestion Procedures
-- Description: Idempotent scripts to transform & migrate legacy Firestore/RTDB
--              document dumps into normalized 3NF relational tables.
-- ============================================================================

-- Function to migrate legacy users from raw JSON staging table
CREATE OR REPLACE FUNCTION migrate_legacy_users(user_data JSONB)
RETURNS VOID AS $$
BEGIN
    INSERT INTO users (
        auth_uid,
        email,
        phone,
        full_name,
        profile_image_url,
        account_status,
        fcm_token,
        created_at
    )
    SELECT
        elem->>'userId' AS auth_uid,
        NULLIF(elem->>'email', '') AS email,
        NULLIF(elem->>'phone', '') AS phone,
        COALESCE(elem->>'name', elem->>'username', 'Livora User') AS full_name,
        elem->>'profileImageUrl' AS profile_image_url,
        COALESCE(elem->>'accountStatus', 'active') AS account_status,
        elem->>'fcmToken' AS fcm_token,
        COALESCE((elem->>'createdAt')::TIMESTAMPTZ, CURRENT_TIMESTAMP)
    FROM jsonb_array_elements(user_data) AS elem
    ON CONFLICT (auth_uid) DO UPDATE SET
        full_name = EXCLUDED.full_name,
        profile_image_url = EXCLUDED.profile_image_url,
        fcm_token = COALESCE(EXCLUDED.fcm_token, users.fcm_token),
        updated_at = CURRENT_TIMESTAMP;
END;
$$ LANGUAGE plpgsql;

-- Function to transform and normalize flat listing JSON into listings & related tables
CREATE OR REPLACE FUNCTION migrate_legacy_listings(listings_data JSONB)
RETURNS VOID AS $$
DECLARE
    listing_rec JSONB;
    v_user_id UUID;
    v_city_id UUID;
    v_area_id UUID;
    v_location_id UUID;
    v_listing_id UUID;
    v_price DECIMAL;
BEGIN
    FOR listing_rec IN SELECT * FROM jsonb_array_elements(listings_data)
    LOOP
        -- 1. Find User Foreign Key
        SELECT id INTO v_user_id FROM users WHERE auth_uid = listing_rec->>'userId';
        IF v_user_id IS NULL THEN
            CONTINUE; -- Skip orphaned listings without valid user
        END IF;

        -- 2. Normalize City
        INSERT INTO cities (name, state, country)
        VALUES (
            COALESCE(listing_rec->'location'->>'city', 'Mumbai'),
            COALESCE(listing_rec->'location'->>'state', 'Maharashtra'),
            'India'
        )
        ON CONFLICT (name, state) DO UPDATE SET name = EXCLUDED.name
        RETURNING id INTO v_city_id;

        -- 3. Normalize Area
        INSERT INTO areas (city_id, name)
        VALUES (
            v_city_id,
            COALESCE(listing_rec->'location'->>'area', listing_rec->>'location', 'General')
        )
        ON CONFLICT (name, city_id) DO UPDATE SET name = EXCLUDED.name
        RETURNING id INTO v_city_id;

        -- 4. Normalize Location Entity
        INSERT INTO locations (
            area_id,
            formatted_address,
            landmark,
            latitude,
            longitude,
            geohash
        ) VALUES (
            v_area_id,
            COALESCE(listing_rec->'location'->>'formatted', listing_rec->>'location', 'Address not specified'),
            listing_rec->>'landmark',
            (listing_rec->'location'->>'latitude')::DECIMAL,
            (listing_rec->'location'->>'longitude')::DECIMAL,
            listing_rec->'location'->>'geohash'
        )
        RETURNING id INTO v_location_id;

        -- 5. Extract Normalized Price (fallback rent / price / startingAt)
        v_price := COALESCE(
            (listing_rec->'pricing'->>'amount')::DECIMAL,
            (listing_rec->>'rent')::DECIMAL,
            (listing_rec->>'price')::DECIMAL,
            (listing_rec->>'startingAt')::DECIMAL,
            500.00
        );

        -- 6. Insert Core Listing Entity
        INSERT INTO listings (
            user_id,
            location_id,
            title,
            description,
            listing_type,
            price,
            deposit,
            brokerage,
            status,
            is_visible,
            contact_name,
            contact_phone,
            expires_at,
            created_at
        ) VALUES (
            v_user_id,
            v_location_id,
            COALESCE(listing_rec->>'title', 'Property Listing'),
            COALESCE(listing_rec->>'description', 'No description provided.'),
            COALESCE(listing_rec->>'type', 'room'),
            v_price,
            COALESCE((listing_rec->'pricing'->>'deposit')::DECIMAL, (listing_rec->>'deposit')::DECIMAL, 0),
            COALESCE((listing_rec->'pricing'->>'brokerage')::DECIMAL, (listing_rec->>'brokerage')::DECIMAL, 0),
            CASE WHEN listing_rec->>'status' = 'active' THEN 'active' ELSE 'pending_payment' END,
            COALESCE((listing_rec->>'visibility')::BOOLEAN, FALSE),
            listing_rec->'contact'->>'name',
            listing_rec->'contact'->>'phone',
            COALESCE((listing_rec->>'expiresAt')::TIMESTAMPTZ, CURRENT_TIMESTAMP + INTERVAL '30 days'),
            COALESCE((listing_rec->>'createdAt')::TIMESTAMPTZ, CURRENT_TIMESTAMP)
        )
        RETURNING id INTO v_listing_id;

        -- 7. Normalize Media / Photos
        IF listing_rec->'media'->>'coverImage' IS NOT NULL THEN
            INSERT INTO listing_media (listing_id, image_url, is_cover, display_order)
            VALUES (v_listing_id, listing_rec->'media'->>'coverImage', TRUE, 0);
        END IF;

        -- 8. Type-Specific Details Normalization (Room / Hostel / Service)
        IF (listing_rec->>'type') = 'room' THEN
            INSERT INTO room_details (
                listing_id,
                room_type,
                flat_size,
                furnishing,
                has_attached_bathroom,
                preferred_gender
            ) VALUES (
                v_listing_id,
                COALESCE(listing_rec->'typeData'->>'roomType', 'private'),
                COALESCE(listing_rec->'typeData'->>'flatSize', '1bhk'),
                COALESCE(listing_rec->'typeData'->>'furnishing', 'unfurnished'),
                COALESCE((listing_rec->'typeData'->>'hasAttachedBathroom')::BOOLEAN, FALSE),
                COALESCE(listing_rec->'typeData'->'preferences'->>'gender', 'any')
            );
        ELSIF (listing_rec->>'type') = 'hostel' THEN
            INSERT INTO hostel_details (
                listing_id,
                hostel_for,
                hostel_type,
                food_included
            ) VALUES (
                v_listing_id,
                COALESCE(listing_rec->>'hostelFor', 'coed'),
                COALESCE(listing_rec->>'hostelType', 'standard'),
                COALESCE((listing_rec->'typeData'->>'foodIncluded')::BOOLEAN, FALSE)
            );
        END IF;

    END LOOP;
END;
$$ LANGUAGE plpgsql;
