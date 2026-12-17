import 'package:cloud_firestore/cloud_firestore.dart';

class DatabaseIndexingService {
  static final DatabaseIndexingService _instance =
      DatabaseIndexingService._internal();
  factory DatabaseIndexingService() => _instance;
  DatabaseIndexingService._internal();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// Get recommended Firestore indexes for optimal performance
  Map<String, List<Map<String, dynamic>>> getRecommendedIndexes() {
    return {
      'listings': [
        {
          'fields': [
            {'fieldPath': 'visibility', 'order': 'ASCENDING'},
            {'fieldPath': 'status', 'order': 'ASCENDING'},
            {'fieldPath': 'createdAt', 'order': 'DESCENDING'},
          ],
          'queryScope': 'COLLECTION',
        },
        {
          'fields': [
            {'fieldPath': 'visibility', 'order': 'ASCENDING'},
            {'fieldPath': 'type', 'order': 'ASCENDING'},
            {'fieldPath': 'createdAt', 'order': 'DESCENDING'},
          ],
          'queryScope': 'COLLECTION',
        },
        {
          'fields': [
            {'fieldPath': 'visibility', 'order': 'ASCENDING'},
            {'fieldPath': 'userId', 'order': 'ASCENDING'},
            {'fieldPath': 'createdAt', 'order': 'DESCENDING'},
          ],
          'queryScope': 'COLLECTION',
        },
        {
          'fields': [
            {'fieldPath': 'visibility', 'order': 'ASCENDING'},
            {'fieldPath': 'pricing.amount', 'order': 'ASCENDING'},
            {'fieldPath': 'createdAt', 'order': 'DESCENDING'},
          ],
          'queryScope': 'COLLECTION',
        },
      ],
      'chat_rooms': [
        {
          'fields': [
            {'fieldPath': 'metadata.lastMessageTime', 'order': 'DESCENDING'},
          ],
          'queryScope': 'COLLECTION',
        },
        {
          'fields': [
            {'fieldPath': 'participants', 'order': 'ASCENDING'},
            {'fieldPath': 'metadata.lastMessageTime', 'order': 'DESCENDING'},
          ],
          'queryScope': 'COLLECTION',
        },
      ],
      'subscriptions': [
        {
          'fields': [
            {'fieldPath': 'status', 'order': 'ASCENDING'},
            {'fieldPath': 'expiresAt', 'order': 'ASCENDING'},
          ],
          'queryScope': 'COLLECTION_GROUP',
        },
      ],
    };
  }

  /// Get Firestore security rules for optimal performance and security
  String getSecurityRules() {
    return '''
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    // User profiles
    match /users/{userId} {
      allow read: if request.auth != null;
      allow write: if request.auth != null && request.auth.uid == userId;
    }
    
    // Room listings
    match /room_listings/{listingId} {
      allow read: if resource.data.visibility == true;
      allow create: if request.auth != null;
      allow update, delete: if request.auth != null && 
        (resource.data.userId == request.auth.uid || request.auth.token.admin == true);
    }
    
    // Hostel listings
    match /hostel_listings/{listingId} {
      allow read: if resource.data.visibility == true;
      allow create: if request.auth != null;
      allow update, delete: if request.auth != null && 
        (resource.data.userId == request.auth.uid || request.auth.token.admin == true);
    }
    
    // Service listings
    match /service_listings/{listingId} {
      allow read: if resource.data.visibility == true;
      allow create: if request.auth != null;
      allow update, delete: if request.auth != null && 
        (resource.data.userId == request.auth.uid || request.auth.token.admin == true);
    }
    
    // Flatmate listings
    match /flatmate_listings/{listingId} {
      allow read: if resource.data.visibility == true;
      allow create: if request.auth != null;
      allow update, delete: if request.auth != null && 
        (resource.data.userId == request.auth.uid || request.auth.token.admin == true);
    }
    
    // Chat rooms
    match /chat_rooms/{chatRoomId} {
      allow read, write: if request.auth != null && 
        (request.auth.uid in resource.data.participants || 
         request.auth.uid in resource.data.metadata.participants);
    }
    
    // Admin access
    match /{document=**} {
      allow read, write: if request.auth != null && request.auth.token.admin == true;
    }
  }
}
''';
  }

  /// Get Realtime Database rules for optimal performance
  String getRealtimeDatabaseRules() {
    return '''
{
  "rules": {
    "chat_rooms": {
      "\$chatRoomId": {
        ".read": "auth != null && (root.child('chat_rooms').child(\$chatRoomId).child('participants').child(auth.uid).val() === true || root.child('chat_rooms').child(\$chatRoomId).child('metadata').child('participants').child(auth.uid).val() === true)",
        ".write": "auth != null && (root.child('chat_rooms').child(\$chatRoomId).child('participants').child(auth.uid).val() === true || root.child('chat_rooms').child(\$chatRoomId).child('metadata').child('participants').child(auth.uid).val() === true)",
        "messages": {
          ".indexOn": ["timestamp"]
        }
      }
    },
    "users": {
      "\$userId": {
        ".read": "auth != null",
        ".write": "auth != null && auth.uid === \$userId"
      },
      "online_status": {
        ".indexOn": ["lastSeen"]
      }
    },
    "fcm_tokens": {
      "\$userId": {
        ".read": "auth != null && auth.uid === \$userId",
        ".write": "auth != null && auth.uid === \$userId"
      }
    }
  }
}
''';
  }

  /// Get optimized query hints
  Map<String, List<String>> getQueryOptimizationHints() {
    return {
      'listings': [
        'Always filter by visibility and status first: .where("visibility", isEqualTo: true).where("status", isEqualTo: "active")',
        'Use type filter for polymorphic queries: .where("type", isEqualTo: "room")',
        'Limit results with .limit() to reduce document reads',
        'Use .orderBy() with indexed fields only',
        'Use cursor-based pagination with .startAfter()',
      ],
      'chat_rooms': [
        'Use participants array index for user conversation lists',
        'Order by metadata.lastMessageTime for recent chats',
        'Limit active stream subscriptions to visible chat windows',
      ],
      'subscriptions': [
        'Filter by status and expiresAt using Collection Group queries',
        'Cache user subscription status in memory repository',
      ],
    };
  }

  /// Get performance monitoring queries
  List<String> getPerformanceMonitoringQueries() {
    return [
      // Check for slow queries
      '''
      SELECT 
        collection_group,
        query_text,
        avg_latency,
        count
      FROM `firestore.googleapis.com/firestore/query_stats`
      WHERE avg_latency > 1000
      ORDER BY avg_latency DESC
      LIMIT 10
      ''',

      // Check for expensive queries
      '''
      SELECT 
        collection_group,
        query_text,
        avg_document_reads,
        count
      FROM `firestore.googleapis.com/firestore/query_stats`
      WHERE avg_document_reads > 100
      ORDER BY avg_document_reads DESC
      LIMIT 10
      ''',

      // Check for unindexed queries
      '''
      SELECT 
        collection_group,
        query_text,
        error_code,
        count
      FROM `firestore.googleapis.com/firestore/query_stats`
      WHERE error_code = 'FAILED_PRECONDITION'
      ORDER BY count DESC
      LIMIT 10
      ''',
    ];
  }

  /// Get cache optimization strategies
  Map<String, String> getCacheOptimizationStrategies() {
    return {
      'memory_cache':
          'Implement LRU cache with size limits to prevent memory leaks',
      'disk_cache':
          'Use persistent cache for offline access and faster startup',
      'image_cache':
          'Implement progressive image loading with proper cache invalidation',
      'query_cache': 'Cache frequently accessed query results with TTL',
      'user_preferences': 'Cache user preferences and settings locally',
      'search_results':
          'Cache search results with proper invalidation on data changes',
    };
  }

  /// Get stream optimization tips
  List<String> getStreamOptimizationTips() {
    return [
      'Always dispose of streams when widgets are disposed',
      'Use StreamController for better control over stream lifecycle',
      'Implement proper error handling in streams',
      'Limit the number of active streams to prevent memory leaks',
      'Use stream transformers for data processing',
      'Implement stream debouncing for search operations',
      'Cache stream results to reduce redundant requests',
    ];
  }
}
