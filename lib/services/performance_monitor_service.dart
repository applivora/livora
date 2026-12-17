import 'package:flutter/foundation.dart';
import 'dart:async';
import 'dart:developer' as developer;

class PerformanceMonitorService {
  static final PerformanceMonitorService _instance =
      PerformanceMonitorService._internal();
  factory PerformanceMonitorService() => _instance;
  PerformanceMonitorService._internal();

  // Performance metrics
  final Map<String, List<Duration>> _operationTimings = {};
  final Map<String, int> _operationCounts = {};
  final Map<String, int> _errorCounts = {};

  // Stopwatch storage for active operations
  final Map<String, Stopwatch> _activeStopwatches = {};

  // Memory usage tracking
  int _peakMemoryUsage = 0;
  int _currentMemoryUsage = 0;

  // Network metrics
  int _totalNetworkRequests = 0;
  int _failedNetworkRequests = 0;
  int _totalDataTransferred = 0;

  // Cache metrics
  int _cacheHits = 0;
  int _cacheMisses = 0;

  // Stream management
  int _activeStreams = 0;
  int _totalStreamsCreated = 0;

  // Performance thresholds
  static const Duration _slowOperationThreshold = Duration(milliseconds: 500);
  static const Duration _verySlowOperationThreshold = Duration(
    milliseconds: 2000,
  );

  // Timer for periodic reporting
  Timer? _reportingTimer;

  /// Start monitoring an operation
  void startOperation(String operationName) {
    if (kDebugMode) {
      developer.log(
        'Starting operation: $operationName',
        name: 'PerformanceMonitor',
      );
    }

    final stopwatch = Stopwatch()..start();
    _activeStopwatches[operationName] = stopwatch;
  }

  /// Stop monitoring an operation
  void stopOperation(String operationName) {
    final stopwatch = _activeStopwatches[operationName];
    if (stopwatch != null) {
      stopwatch.stop();

      final duration = stopwatch.elapsed;
      _operationTimings.putIfAbsent(operationName, () => []).add(duration);

      // Update operation count
      _operationCounts[operationName] =
          (_operationCounts[operationName] ?? 0) + 1;

      // Check if operation is slow
      if (duration > _verySlowOperationThreshold) {
        _logSlowOperation(operationName, duration, 'VERY_SLOW');
      } else if (duration > _slowOperationThreshold) {
        _logSlowOperation(operationName, duration, 'SLOW');
      }

      // Clean up stopwatch
      _activeStopwatches.remove(operationName);

      if (kDebugMode) {
        developer.log(
          'Operation completed: $operationName in ${duration.inMilliseconds}ms',
          name: 'PerformanceMonitor',
        );
      }
    }
  }

  /// Record a network request
  void recordNetworkRequest({required bool success, required int dataSize}) {
    _totalNetworkRequests++;
    if (!success) {
      _failedNetworkRequests++;
    }
    _totalDataTransferred += dataSize;
  }

  /// Record cache hit/miss
  void recordCacheHit() => _cacheHits++;
  void recordCacheMiss() => _cacheMisses++;

  /// Track stream creation/disposal
  void streamCreated() {
    _activeStreams++;
    _totalStreamsCreated++;
  }

  void streamDisposed() {
    _activeStreams = (_activeStreams - 1).clamp(0, double.infinity).toInt();
  }

  /// Record an error
  void recordError(String operationName, String error) {
    _errorCounts[operationName] = (_errorCounts[operationName] ?? 0) + 1;

    if (kDebugMode) {
      developer.log(
        'Error in $operationName: $error',
        name: 'PerformanceMonitor',
      );
    }
  }

  /// Update memory usage
  void updateMemoryUsage(int bytes) {
    _currentMemoryUsage = bytes;
    if (bytes > _peakMemoryUsage) {
      _peakMemoryUsage = bytes;
    }
  }

  /// Get performance summary
  Map<String, dynamic> getPerformanceSummary() {
    final summary = <String, dynamic>{};

    // Operation performance
    for (final entry in _operationTimings.entries) {
      final operationName = entry.key;
      if (operationName.endsWith('_stopwatch')) continue;

      final timings = entry.value;
      if (timings.isNotEmpty) {
        final avgDuration =
            timings.map((d) => d.inMicroseconds).reduce((a, b) => a + b) /
            timings.length;
        final minDuration = timings
            .map((d) => d.inMicroseconds)
            .reduce((a, b) => a < b ? a : b);
        final maxDuration = timings
            .map((d) => d.inMicroseconds)
            .reduce((a, b) => a > b ? a : b);

        summary['${operationName}_avg_ms'] =
            (avgDuration / 1000).roundToDouble();
        summary['${operationName}_min_ms'] =
            (minDuration / 1000).roundToDouble();
        summary['${operationName}_max_ms'] =
            (maxDuration / 1000).roundToDouble();
        summary['${operationName}_count'] =
            _operationCounts[operationName] ?? 0;
      }
    }

    // Error counts
    summary['errors'] = _errorCounts;

    // Network metrics
    summary['network_requests_total'] = _totalNetworkRequests;
    summary['network_requests_failed'] = _failedNetworkRequests;
    summary['network_success_rate'] =
        _totalNetworkRequests > 0
            ? ((_totalNetworkRequests - _failedNetworkRequests) /
                    _totalNetworkRequests *
                    100)
                .roundToDouble()
            : 0.0;
    summary['data_transferred_mb'] =
        (_totalDataTransferred / (1024 * 1024)).roundToDouble();

    // Cache metrics
    final totalCacheAccess = _cacheHits + _cacheMisses;
    summary['cache_hit_rate'] =
        totalCacheAccess > 0
            ? (_cacheHits / totalCacheAccess * 100).roundToDouble()
            : 0.0;
    summary['cache_hits'] = _cacheHits;
    summary['cache_misses'] = _cacheMisses;

    // Stream metrics
    summary['active_streams'] = _activeStreams;
    summary['total_streams_created'] = _totalStreamsCreated;

    // Memory metrics
    summary['current_memory_mb'] =
        (_currentMemoryUsage / (1024 * 1024)).roundToDouble();
    summary['peak_memory_mb'] =
        (_peakMemoryUsage / (1024 * 1024)).roundToDouble();

    return summary;
  }

  /// Get slow operations
  List<Map<String, dynamic>> getSlowOperations() {
    final slowOperations = <Map<String, dynamic>>[];

    for (final entry in _operationTimings.entries) {
      final operationName = entry.key;
      if (operationName.endsWith('_stopwatch')) continue;

      final timings = entry.value;
      final slowTimings =
          timings.where((d) => d > _slowOperationThreshold).toList();

      if (slowTimings.isNotEmpty) {
        slowOperations.add({
          'operation': operationName,
          'slow_count': slowTimings.length,
          'total_count': timings.length,
          'slow_percentage':
              (slowTimings.length / timings.length * 100).roundToDouble(),
          'avg_slow_duration_ms':
              (slowTimings
                          .map((d) => d.inMicroseconds)
                          .reduce((a, b) => a + b) /
                      slowTimings.length /
                      1000)
                  .roundToDouble(),
        });
      }
    }

    return slowOperations;
  }

  /// Start periodic reporting
  void startPeriodicReporting({
    Duration interval = const Duration(minutes: 5),
  }) {
    _reportingTimer?.cancel();
    _reportingTimer = Timer.periodic(interval, (timer) {
      _reportPerformance();
    });
  }

  /// Stop periodic reporting
  void stopPeriodicReporting() {
    _reportingTimer?.cancel();
    _reportingTimer = null;
  }

  /// Generate performance report
  void _reportPerformance() {
    final summary = getPerformanceSummary();
    final slowOperations = getSlowOperations();

    if (kDebugMode) {
      developer.log('=== PERFORMANCE REPORT ===', name: 'PerformanceMonitor');
      developer.log('Summary: $summary', name: 'PerformanceMonitor');

      if (slowOperations.isNotEmpty) {
        developer.log('Slow Operations:', name: 'PerformanceMonitor');
        for (final op in slowOperations) {
          developer.log(
            '  ${op['operation']}: ${op['slow_percentage']}% slow (${op['slow_count']}/${op['total_count']})',
            name: 'PerformanceMonitor',
          );
        }
      }

      // Check for potential issues
      if (summary['active_streams'] > 10) {
        developer.log(
          'WARNING: High number of active streams (${summary['active_streams']})',
          name: 'PerformanceMonitor',
        );
      }

      if (summary['cache_hit_rate'] < 50) {
        developer.log(
          'WARNING: Low cache hit rate (${summary['cache_hit_rate']}%)',
          name: 'PerformanceMonitor',
        );
      }

      if (summary['network_success_rate'] < 90) {
        developer.log(
          'WARNING: Low network success rate (${summary['network_success_rate']}%)',
          name: 'PerformanceMonitor',
        );
      }
    }
  }

  /// Log slow operation
  void _logSlowOperation(
    String operationName,
    Duration duration,
    String severity,
  ) {
    if (kDebugMode) {
      developer.log(
        '$severity OPERATION: $operationName took ${duration.inMilliseconds}ms',
        name: 'PerformanceMonitor',
      );
    }
  }

  /// Reset all metrics
  void resetMetrics() {
    _operationTimings.clear();
    _operationCounts.clear();
    _errorCounts.clear();
    _totalNetworkRequests = 0;
    _failedNetworkRequests = 0;
    _totalDataTransferred = 0;
    _cacheHits = 0;
    _cacheMisses = 0;
    _activeStreams = 0;
    _totalStreamsCreated = 0;
    _peakMemoryUsage = 0;
    _currentMemoryUsage = 0;
  }

  /// Dispose resources
  void dispose() {
    stopPeriodicReporting();
  }
}

/// Extension to make performance monitoring easier
extension PerformanceMonitoring on Object {
  Future<T> monitorOperation<T>(
    String operationName,
    Future<T> Function() operation,
  ) async {
    final monitor = PerformanceMonitorService();
    monitor.startOperation(operationName);

    try {
      final result = await operation();
      monitor.stopOperation(operationName);
      return result;
    } catch (e) {
      monitor.recordError(operationName, e.toString());
      monitor.stopOperation(operationName);
      rethrow;
    }
  }
}
