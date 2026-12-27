# Database Schema & Architecture Guide - Livora

This document details the database architecture of Livora, spanning **Cloud Firestore** (document database) and **Firebase Realtime Database (RTDB)** (realtime messaging engine), complete with schemas, indexing rules, security policies, and data lifecycle management.

---

## 1. Cloud Firestore Architecture

Firestore acts as the primary persistence layer for structured entity records, user profiles, market listings, membership orders, and aggregated bundles.

```mermaid
erDiagram
    USERS ||--o{ LISTINGS : "owns"
    USERS ||--o{ ORDERS : "initiates"
    USERS ||--o{ USER_MEMBERSHIP : "possesses"
    USERS ||--o{ REPORTS : "files"
    LISTINGS ||--o{ REPORTS : "targeted by"
    ORDERS ||--|| WEBHOOKS : "verified by"
```

---

## 2. Firestore Collections Catalog

### 2.1 `/users/{userId}`
- **Data Ownership**: User account profile owner (`auth.uid === userId`).
- **Schema**:
  | Field | Type | Required | Description |
  | :--- | :--- | :--- | :--- |
  | `uid` | String | Yes | Firebase Auth User ID |
  | `name` | String | Yes | Display name |
  | `email` | String | No | Email address |
  | `phoneNumber` | String | Yes | Phone number used for OTP auth |
  | `photoUrl` | String | No | Cloudinary profile image URL |
  | `accountStatus` | String | Yes | `'active'`, `'suspended'`, `'admin'` |
  | `fcmToken` | String | No | Active FCM token for push notifications |
  | `isOnline` | Boolean | No | Presence flag updated via app lifecycle |
  | `createdAt` | Timestamp | Yes | Profile creation date |

### 2.2 `/listings/{listingId}` (Unified Listings Collection)
- **Data Ownership**: Owner defined by `userId` field. Read access public (`visibility == true`).
- **Schema**:
  | Field | Type | Required | Description |
  | :--- | :--- | :--- | :--- |
  | `id` | String | Yes | Listing Document ID |
  | `userId` | String | Yes | Owner's Firebase Auth User ID |
  | `type` | String | Yes | `'room'`, `'hostel'`, `'service'`, `'flatmate'` |
  | `title` | String | Yes | Title (3–100 characters) |
  | `description` | String | Yes | Description (10–2000 characters) |
  | `location` | String | Yes | Address or locality string |
  | `price` / `rent` / `budget` | Number | Yes | Numeric cost value |
  | `media` | Array<String> | Yes | List of Cloudinary photo URLs |
  | `typeData` | Map | Yes | Type-specific metadata (e.g. amenities, room sharing) |
  | `position` | Map | No | `{ geohash: String, geopoint: GeoPoint }` for radius search |
  | `visibility` | Boolean | Yes | Publication flag |
  | `status` | String | Yes | `'active'`, `'expired'`, `'draft'` |
  | `createdAt` | Timestamp | Yes | Listing publish date |
  | `expiryDate` | Timestamp | No | Auto-expiration date monitored by Cloud Function |

### 2.3 `/orders/{orderId}`
- **Data Ownership**: Admin writeable, read accessible by target user.
- **Schema**: Stores Razorpay order transaction records including `orderId`, `userId`, `amount`, `status` (`'created'`, `'fulfilled'`, `'failed'`), `paymentId`, and `updatedAt`.

### 2.4 `/user_membership/{userId}`
- **Data Ownership**: System/Admin managed. Read accessible by owner.
- **Schema**: Tracks membership tier (`'free'`, `'silver'`, `'gold'`, `'platinum'`), `validUntil` timestamp, `listingsQuota`, and `activeFeatures`.

---

## 3. Realtime Database (RTDB) Architecture

RTDB provides high-performance, low-latency communication channels for chat messaging.

### 3.1 RTDB Node Hierarchy
```
{
  "chat_rooms": {
    "$roomId": {
      "metadata": {
        "participants": {
          "user_id_1": true,
          "user_id_2": true
        },
        "lastMessage": "Hey! Is the room still available?",
        "lastMessageTime": 1722345678900
      },
      "messages": {
        "2026_07": {
          "$messageId": {
            "senderId": "user_id_1",
            "content": "Hey! Is the room still available?",
            "timestamp": 1722345678900
          }
        }
      }
    }
  },
  "user_chats": {
    "$uid": {
      "$roomId": {
        "otherUserId": "user_id_2",
        "lastMessage": "Hey! Is the room still available?",
        "lastMessageTime": 1722345678900,
        "lastSenderId": "user_id_1"
      }
    }
  },
  "users": {
    "$userId": {
      "online": true,
      "lastSeen": 1722345678900,
      "fcmToken": "eXz..."
    }
  }
}
```

---

## 4. Security & Validation Rules Summary

- **Firestore Rules (`firestore.rules`)**:
  - Validates title size (`3..100`), description size (`10..2000`), price fields, and user identity.
  - Grants admin write privileges based on `/users/{uid}.accountStatus == 'admin'`.
- **RTDB Rules (`database.rules.json`)**:
  - Restricts `chat_rooms/$roomId` to the two users whose UIDs form the room ID, or UIDs in `metadata/participants/$uid`.
  - `/chat_rooms` itself can't be queried. List a user's chats from `user_chats/$uid`, which is written with every message.
  - Enforces monthly partition regex pattern `/^\d{4}_\d{2}$/`.
  - Limits message content size to maximum 5,000 characters.

---

## 5. Indexes & Maintenance Policies

- **Firestore Composite Indexes (`firestore.indexes.json`)**:
  - Composite indexes configured for querying `type` + `visibility` + `createdAt DESC`, and `userId` + `createdAt DESC`.
- **Data Retention & Cron Purging**:
  - Expired listings are hidden after 24 hours by `deleteExpiredListings` (scheduled daily at 00:15 UTC).
  - RTDB Chat Partitions older than 90 days are archived/purged by `cleanupOldChatPartitions` (scheduled monthly).
