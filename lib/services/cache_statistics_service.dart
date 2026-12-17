/// Service to track cache performance statistics across the app
class CacheStatisticsService {
  static final CacheStatisticsService _instance =
      CacheStatisticsService._internal();
  factory CacheStatisticsService() => _instance;
  CacheStatisticsService._internal();

  // Statistics counters
  int _firestoreCacheHits = 0;
  int _firestoreCacheMisses = 0;
  int _bundleCacheHits = 0;
  int _bundleCacheMisses = 0;
  int _rtdbCacheHits = 0;
  int _rtdbCacheMisses = 0;

  DateTime _statsStartTime = DateTime.now();

  /// Record Firestore cache hit
  void recordFirestoreCacheHit() {
    _firestoreCacheHits++;
  }

  /// Record Firestore cache miss
  void recordFirestoreCacheMiss() {
    _firestoreCacheMisses++;
  }

  /// Record bundle cache hit
  void recordBundleCacheHit() {
    _bundleCacheHits++;
  }

  /// Record bundle cache miss
  void recordBundleCacheMiss() {
    _bundleCacheMisses++;
  }

  /// Record RTDB cache hit
  void recordRTDBCacheHit() {
    _rtdbCacheHits++;
  }

  /// Record RTDB cache miss
  void recordRTDBCacheMiss() {
    _rtdbCacheMisses++;
  }

  /// Get comprehensive cache statistics
  Map<String, dynamic> getStatistics() {
    final totalFirestoreRequests = _firestoreCacheHits + _firestoreCacheMisses;
    final totalBundleRequests = _bundleCacheHits + _bundleCacheMisses;
    final totalRTDBRequests = _rtdbCacheHits + _rtdbCacheMisses;
    final totalRequests =
        totalFirestoreRequests + totalBundleRequests + totalRTDBRequests;

    final firestoreHitRate =
        totalFirestoreRequests > 0
            ? (_firestoreCacheHits / totalFirestoreRequests * 100)
            : 0.0;
    final bundleHitRate =
        totalBundleRequests > 0
            ? (_bundleCacheHits / totalBundleRequests * 100)
            : 0.0;
    final rtdbHitRate =
        totalRTDBRequests > 0
            ? (_rtdbCacheHits / totalRTDBRequests * 100)
            : 0.0;
    final overallHitRate =
        totalRequests > 0
            ? ((_firestoreCacheHits + _bundleCacheHits + _rtdbCacheHits) /
                totalRequests *
                100)
            : 0.0;

    final uptime = DateTime.now().difference(_statsStartTime);

    return {
      'uptime': {
        'seconds': uptime.inSeconds,
        'minutes': uptime.inMinutes,
        'hours': uptime.inHours,
      },
      'firestore': {
        'hits': _firestoreCacheHits,
        'misses': _firestoreCacheMisses,
        'total': totalFirestoreRequests,
        'hitRate': firestoreHitRate.toStringAsFixed(2) + '%',
      },
      'bundle': {
        'hits': _bundleCacheHits,
        'misses': _bundleCacheMisses,
        'total': totalBundleRequests,
        'hitRate': bundleHitRate.toStringAsFixed(2) + '%',
      },
      'rtdb': {
        'hits': _rtdbCacheHits,
        'misses': _rtdbCacheMisses,
        'total': totalRTDBRequests,
        'hitRate': rtdbHitRate.toStringAsFixed(2) + '%',
      },
      'overall': {
        'totalHits': _firestoreCacheHits + _bundleCacheHits + _rtdbCacheHits,
        'totalMisses':
            _firestoreCacheMisses + _bundleCacheMisses + _rtdbCacheMisses,
        'totalRequests': totalRequests,
        'hitRate': overallHitRate.toStringAsFixed(2) + '%',
      },
    };
  }

  /// Reset all statistics
  void resetStatistics() {
    _firestoreCacheHits = 0;
    _firestoreCacheMisses = 0;
    _bundleCacheHits = 0;
    _bundleCacheMisses = 0;
    _rtdbCacheHits = 0;
    _rtdbCacheMisses = 0;
    _statsStartTime = DateTime.now();
  }

  /// Export statistics as CSV string
  String exportAsCSV() {
    final stats = getStatistics();
    return '''
Type,Hits,Misses,Total,HitRate
Firestore,${stats['firestore']['hits']},${stats['firestore']['misses']},${stats['firestore']['total']},${stats['firestore']['hitRate']}
Bundle,${stats['bundle']['hits']},${stats['bundle']['misses']},${stats['bundle']['total']},${stats['bundle']['hitRate']}
RTDB,${stats['rtdb']['hits']},${stats['rtdb']['misses']},${stats['rtdb']['total']},${stats['rtdb']['hitRate']}
Overall,${stats['overall']['totalHits']},${stats['overall']['totalMisses']},${stats['overall']['totalRequests']},${stats['overall']['hitRate']}
''';
  }

  /// Get formatted summary for display
  String getFormattedSummary() {
    final stats = getStatistics();
    return '''
Cache Performance Summary
========================
Uptime: ${stats['uptime']['hours']}h ${stats['uptime']['minutes'] % 60}m

Firestore: ${stats['firestore']['hitRate']} hit rate (${stats['firestore']['hits']}/${stats['firestore']['total']})
Bundle: ${stats['bundle']['hitRate']} hit rate (${stats['bundle']['hits']}/${stats['bundle']['total']})
RTDB: ${stats['rtdb']['hitRate']} hit rate (${stats['rtdb']['hits']}/${stats['rtdb']['total']})

Overall: ${stats['overall']['hitRate']} hit rate (${stats['overall']['totalHits']}/${stats['overall']['totalRequests']})
''';
  }
}
