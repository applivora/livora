import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../services/optimized_data_service.dart';
import '../services/optimized_image_service.dart';
import '../services/performance_monitor_service.dart';

/// Generic optimized paginated list widget with infinite scroll
class OptimizedPaginatedList<T> extends StatefulWidget {
  final Future<PaginatedResult<T>> Function({
    int pageSize,
    Map<String, dynamic>? filters,
    DocumentSnapshot? lastDocument,
  })
  dataFetcher;

  final Widget Function(T item, int index) itemBuilder;
  final Widget Function()? emptyStateBuilder;
  final Widget Function(String error)? errorStateBuilder;
  final Widget Function()? loadingBuilder;
  final int pageSize;
  final Map<String, dynamic>? initialFilters;
  final bool enablePullToRefresh;
  final ScrollController? scrollController;
  final EdgeInsets? padding;

  const OptimizedPaginatedList({
    super.key,
    required this.dataFetcher,
    required this.itemBuilder,
    this.emptyStateBuilder,
    this.errorStateBuilder,
    this.loadingBuilder,
    this.pageSize = 20,
    this.initialFilters,
    this.enablePullToRefresh = true,
    this.scrollController,
    this.padding,
  });

  @override
  State<OptimizedPaginatedList<T>> createState() =>
      _OptimizedPaginatedListState<T>();
}

class _OptimizedPaginatedListState<T> extends State<OptimizedPaginatedList<T>> {
  final List<T> _items = [];
  bool _isLoading = false;
  bool _hasMore = true;
  DocumentSnapshot? _lastDocument;
  String? _error;
  final ScrollController _scrollController = ScrollController();
  final PerformanceMonitorService _performanceMonitor =
      PerformanceMonitorService();

  @override
  void initState() {
    super.initState();
    _loadInitialData();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 200) {
      _loadMoreData();
    }
  }

  Future<void> _loadInitialData() async {
    if (_isLoading) return;

    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      _performanceMonitor.startOperation('paginated_list_initial_load');

      final result = await widget.dataFetcher(
        pageSize: widget.pageSize,
        filters: widget.initialFilters,
      );

      _performanceMonitor.stopOperation('paginated_list_initial_load');

      setState(() {
        _items.clear();
        _items.addAll(result.data);
        _lastDocument = result.lastDocument;
        _hasMore = result.hasMore;
        _isLoading = false;
      });
    } catch (e) {
      _performanceMonitor.recordError(
        'paginated_list_initial_load',
        e.toString(),
      );
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  Future<void> _loadMoreData() async {
    if (_isLoading || !_hasMore) return;

    setState(() {
      _isLoading = true;
    });

    try {
      _performanceMonitor.startOperation('paginated_list_load_more');

      final result = await widget.dataFetcher(
        pageSize: widget.pageSize,
        filters: widget.initialFilters,
        lastDocument: _lastDocument,
      );

      _performanceMonitor.stopOperation('paginated_list_load_more');

      setState(() {
        _items.addAll(result.data);
        _lastDocument = result.lastDocument;
        _hasMore = result.hasMore;
        _isLoading = false;
      });
    } catch (e) {
      _performanceMonitor.recordError('paginated_list_load_more', e.toString());
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  Future<void> _refresh() async {
    _lastDocument = null;
    _hasMore = true;
    await _loadInitialData();
  }

  @override
  Widget build(BuildContext context) {
    if (_error != null && _items.isEmpty) {
      return widget.errorStateBuilder?.call(_error!) ??
          Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.error_outline, size: 64, color: Colors.grey[400]),
                const SizedBox(height: 16),
                Text(
                  'Failed to load data',
                  style: TextStyle(color: Colors.grey[600], fontSize: 16),
                ),
                const SizedBox(height: 8),
                Text(
                  _error!,
                  style: TextStyle(color: Colors.grey[500], fontSize: 14),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: _loadInitialData,
                  child: const Text('Retry'),
                ),
              ],
            ),
          );
    }

    if (_items.isEmpty && _isLoading) {
      return widget.loadingBuilder?.call() ??
          const Center(child: CircularProgressIndicator());
    }

    if (_items.isEmpty) {
      return widget.emptyStateBuilder?.call() ??
          Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.inbox_outlined, size: 64, color: Colors.grey[400]),
                const SizedBox(height: 16),
                Text(
                  'No items found',
                  style: TextStyle(color: Colors.grey[600], fontSize: 16),
                ),
              ],
            ),
          );
    }

    return RefreshIndicator(
      onRefresh: widget.enablePullToRefresh ? _refresh : () async {},
      child: ListView.builder(
        controller: widget.scrollController ?? _scrollController,
        padding: widget.padding,
        itemCount: _items.length + (_hasMore ? 1 : 0),
        itemBuilder: (context, index) {
          if (index == _items.length) {
            return _buildLoadMoreIndicator();
          }
          return widget.itemBuilder(_items[index], index);
        },
      ),
    );
  }

  Widget _buildLoadMoreIndicator() {
    if (_isLoading) {
      return const Padding(
        padding: EdgeInsets.all(16.0),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    return const SizedBox.shrink();
  }
}

/// Specialized room list widget
class OptimizedRoomList extends StatelessWidget {
  final Map<String, dynamic>? filters;
  final Widget Function(Map<String, dynamic> room, int index) itemBuilder;
  final Widget Function()? emptyStateBuilder;
  final Widget Function(String error)? errorStateBuilder;
  final int pageSize;

  const OptimizedRoomList({
    super.key,
    this.filters,
    required this.itemBuilder,
    this.emptyStateBuilder,
    this.errorStateBuilder,
    this.pageSize = 20,
  });

  @override
  Widget build(BuildContext context) {
    return OptimizedPaginatedList<Map<String, dynamic>>(
      dataFetcher:
          ({
            int pageSize = 20,
            Map<String, dynamic>? filters,
            DocumentSnapshot? lastDocument,
          }) => OptimizedDataService().getRoomsPaginated(
            pageSize: pageSize,
            filters: filters,
            lastDocument: lastDocument,
          ),
      itemBuilder: itemBuilder,
      emptyStateBuilder: emptyStateBuilder,
      errorStateBuilder: errorStateBuilder,
      pageSize: pageSize,
      initialFilters: filters,
    );
  }
}

/// Specialized hostel list widget
class OptimizedHostelList extends StatelessWidget {
  final Map<String, dynamic>? filters;
  final Widget Function(Map<String, dynamic> hostel, int index) itemBuilder;
  final Widget Function()? emptyStateBuilder;
  final Widget Function(String error)? errorStateBuilder;
  final int pageSize;

  const OptimizedHostelList({
    super.key,
    this.filters,
    required this.itemBuilder,
    this.emptyStateBuilder,
    this.errorStateBuilder,
    this.pageSize = 20,
  });

  @override
  Widget build(BuildContext context) {
    return OptimizedPaginatedList<Map<String, dynamic>>(
      dataFetcher:
          ({
            int pageSize = 20,
            Map<String, dynamic>? filters,
            DocumentSnapshot? lastDocument,
          }) => OptimizedDataService().getHostelsPaginated(
            pageSize: pageSize,
            filters: filters,
            lastDocument: lastDocument,
          ),
      itemBuilder: itemBuilder,
      emptyStateBuilder: emptyStateBuilder,
      errorStateBuilder: errorStateBuilder,
      pageSize: pageSize,
      initialFilters: filters,
    );
  }
}

/// Specialized service list widget
class OptimizedServiceList extends StatelessWidget {
  final Map<String, dynamic>? filters;
  final Widget Function(Map<String, dynamic> service, int index) itemBuilder;
  final Widget Function()? emptyStateBuilder;
  final Widget Function(String error)? errorStateBuilder;
  final int pageSize;

  const OptimizedServiceList({
    super.key,
    this.filters,
    required this.itemBuilder,
    this.emptyStateBuilder,
    this.errorStateBuilder,
    this.pageSize = 20,
  });

  @override
  Widget build(BuildContext context) {
    return OptimizedPaginatedList<Map<String, dynamic>>(
      dataFetcher:
          ({
            int pageSize = 20,
            Map<String, dynamic>? filters,
            DocumentSnapshot? lastDocument,
          }) => OptimizedDataService().getServicesPaginated(
            pageSize: pageSize,
            filters: filters,
            lastDocument: lastDocument,
          ),
      itemBuilder: itemBuilder,
      emptyStateBuilder: emptyStateBuilder,
      errorStateBuilder: errorStateBuilder,
      pageSize: pageSize,
      initialFilters: filters,
    );
  }
}

/// Specialized flatmate list widget
class OptimizedFlatmateList extends StatelessWidget {
  final Map<String, dynamic>? filters;
  final Widget Function(Map<String, dynamic> flatmate, int index) itemBuilder;
  final Widget Function()? emptyStateBuilder;
  final Widget Function(String error)? errorStateBuilder;
  final int pageSize;

  const OptimizedFlatmateList({
    super.key,
    this.filters,
    required this.itemBuilder,
    this.emptyStateBuilder,
    this.errorStateBuilder,
    this.pageSize = 20,
  });

  @override
  Widget build(BuildContext context) {
    return OptimizedPaginatedList<Map<String, dynamic>>(
      dataFetcher:
          ({
            int pageSize = 20,
            Map<String, dynamic>? filters,
            DocumentSnapshot? lastDocument,
          }) => OptimizedDataService().getFlatmatesPaginated(
            pageSize: pageSize,
            filters: filters,
            lastDocument: lastDocument,
          ),
      itemBuilder: itemBuilder,
      emptyStateBuilder: emptyStateBuilder,
      errorStateBuilder: errorStateBuilder,
      pageSize: pageSize,
      initialFilters: filters,
    );
  }
}

/// Optimized image list widget with preloading
class OptimizedImageList extends StatelessWidget {
  final List<String> imageUrls;
  final double? width;
  final double? height;
  final BoxFit fit;
  final Widget Function(String url, int index)? itemBuilder;
  final EdgeInsets? padding;

  const OptimizedImageList({
    super.key,
    required this.imageUrls,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.itemBuilder,
    this.padding,
  });

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      scrollDirection: Axis.horizontal,
      padding: padding,
      itemCount: imageUrls.length,
      itemBuilder: (context, index) {
        final url = imageUrls[index];

        if (itemBuilder != null) {
          return itemBuilder!(url, index);
        }

        return OptimizedImageService().buildListImage(
          imageUrl: url,
          width: width ?? 100,
          height: height ?? 100,
          context: context,
          fit: fit,
        );
      },
    );
  }
}
