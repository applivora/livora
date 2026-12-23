import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:buddy/config/category_style.dart';
import 'package:buddy/config/livora_tokens.dart';
import 'package:buddy/models/filter_criteria.dart';
import 'package:buddy/models/listing_filter.dart';
import 'package:buddy/models/service_types.dart';
import 'package:buddy/services/bundle_service.dart';
import 'package:buddy/services/optimized_data_service.dart';
import 'package:buddy/widgets/common/active_filter_bar.dart';
import 'package:buddy/widgets/common/advanced_filter_bottom_sheet.dart';
import 'package:buddy/widgets/ios_tab_bar.dart';
import 'package:buddy/widgets/listing/listing_card.dart';
import 'package:buddy/widgets/livora/lv_button.dart';
import 'package:buddy/widgets/livora/lv_empty_state.dart';
import 'package:buddy/widgets/livora/lv_skeleton.dart';

typedef Listing = Map<String, dynamic>;

/// One page of live listings, newest first. Throws when loading fails.
Future<PaginatedResult<Listing>> loadListings(
  String category, {
  int pageSize = 50,
  DocumentSnapshot? after,
}) async {
  final service = OptimizedDataService();
  final load = switch (category) {
    'hostel' => service.getHostelsPaginated,
    'service' => service.getServicesPaginated,
    'flatmate' => service.getFlatmatesPaginated,
    _ => service.getRoomsPaginated,
  };
  final result = await load(
    pageSize: pageSize,
    lastDocument: after,
    filters: {'visibility': true},
  );
  if (result.hasError) throw StateError(result.error!);
  return result;
}

Future<void> clearListingCache() async {
  OptimizedDataService().clearAllCache();
  await BundleService().clearBundleCache();
}

/// Filters and results for one category.
class ListingBrowser extends StatefulWidget {
  final String category;
  final TextEditingController search;
  final ValueNotifier<FilterCriteria> criteria;

  /// Scrolls away with the results.
  final List<Widget> header;
  final Comparator<Listing>? compare;
  final Widget? Function(Listing listing)? badgeFor;
  final ValueChanged<List<Listing>>? onLoaded;

  const ListingBrowser({
    super.key,
    required this.category,
    required this.search,
    required this.criteria,
    this.header = const [],
    this.compare,
    this.badgeFor,
    this.onLoaded,
  });

  @override
  State<ListingBrowser> createState() => _ListingBrowserState();
}

class _ListingBrowserState extends State<ListingBrowser> {
  List<Listing> _all = [];
  DocumentSnapshot? _last;
  bool _hasMore = false;
  bool _loading = true;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool more = false}) async {
    if (!more) {
      setState(() {
        _loading = _all.isEmpty;
        _failed = false;
      });
    }
    try {
      final page = await loadListings(
        widget.category,
        after: more ? _last : null,
      );
      if (!mounted) return;
      setState(() {
        _all = more ? [..._all, ...page.data] : page.data;
        _last = page.lastDocument;
        _hasMore = page.hasMore && page.lastDocument != null;
        _loading = false;
        _failed = false;
      });
      widget.onLoaded?.call(_all);
    } catch (e) {
      debugPrint('Could not load ${widget.category} listings: $e');
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failed = _all.isEmpty;
      });
      if (_all.isNotEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not load more. Try again.')),
        );
      }
    }
  }

  Future<void> _refresh() async {
    await clearListingCache();
    await _load();
  }

  List<Listing> _results() {
    final found = [
      for (final d in _all)
        if (matchesSearch(d, widget.search.text) &&
            matchesCriteria(widget.category, d, widget.criteria.value))
          d,
    ];
    final compare = widget.compare;
    if (compare == null) return found;
    // List.sort is not stable, so keep the original order on ties
    final ranked =
        found.indexed.toList()..sort((a, b) {
          final result = compare(a.$2, b.$2);
          return result != 0 ? result : a.$1.compareTo(b.$1);
        });
    return [for (final r in ranked) r.$2];
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([widget.search, widget.criteria]),
    builder: (context, _) {
      final results = _loading || _failed ? const <Listing>[] : _results();
      final columns = (MediaQuery.sizeOf(context).width / 420).floor().clamp(
        1,
        3,
      );
      final rows = (results.length / columns).ceil();
      return RefreshIndicator(
        onRefresh: _refresh,
        child: CustomScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(
                LivoraTokens.space16,
                LivoraTokens.space8,
                LivoraTokens.space16,
                LivoraTokens.space12,
              ),
              sliver: SliverList.list(children: [...widget.header, _filters()]),
            ),
            if (_loading)
              SliverPadding(
                padding: const EdgeInsets.symmetric(
                  horizontal: LivoraTokens.space16,
                ),
                sliver: SliverList.list(
                  children: const [
                    LvSkeleton(height: 220),
                    SizedBox(height: LivoraTokens.space16),
                    LvSkeleton(height: 220),
                  ],
                ),
              )
            else if (results.isEmpty)
              SliverToBoxAdapter(child: _empty())
            else
              SliverPadding(
                padding: const EdgeInsets.symmetric(
                  horizontal: LivoraTokens.space16,
                ),
                sliver: SliverList.separated(
                  itemCount: rows,
                  separatorBuilder:
                      (_, __) => const SizedBox(height: LivoraTokens.space16),
                  itemBuilder:
                      (context, row) => Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (var c = 0; c < columns; c++) ...[
                            if (c > 0)
                              const SizedBox(width: LivoraTokens.space16),
                            Expanded(child: _card(results, row * columns + c)),
                          ],
                        ],
                      ),
                ),
              ),
            if (_hasMore && !_loading)
              SliverPadding(
                padding: const EdgeInsets.all(LivoraTokens.space16),
                sliver: SliverToBoxAdapter(
                  child: LvButton(
                    label: 'Show more',
                    style: LvButtonStyle.secondary,
                    onPressed: () => _load(more: true),
                  ),
                ),
              ),
            SliverToBoxAdapter(
              child: SizedBox(height: IosTabBar.scrollBottomInset(context)),
            ),
          ],
        ),
      );
    },
  );

  Widget _card(List<Listing> results, int i) =>
      i >= results.length
          ? const SizedBox.shrink()
          : ListingCard(
            category: widget.category,
            data: results[i],
            badge: widget.badgeFor?.call(results[i]),
          );

  Widget _filters() {
    final criteria = widget.criteria;
    final bar = ActiveFilterBar(
      criteria: criteria.value,
      category: widget.category,
      onCriteriaChanged: (c) => criteria.value = c,
      onOpenFilter:
          () => AdvancedFilterBottomSheet.show(
            context: context,
            initialCriteria: criteria.value,
            category: widget.category,
            onApply: (c) => criteria.value = c,
          ),
    );
    if (widget.category != 'service') return bar;
    final t = context.tokens;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final kind in serviceKinds)
                Padding(
                  padding: const EdgeInsets.only(right: LivoraTokens.space8),
                  child: ChoiceChip(
                    label: Text(kind.label),
                    avatar: Icon(
                      serviceIcon(kind.value),
                      color: CategoryStyle.service.accent(context),
                    ),
                    showCheckmark: false,
                    labelStyle: t.body,
                    backgroundColor: t.surface,
                    selectedColor: CategoryStyle.service.tint(context),
                    selected: criteria.value.roomType == kind.value,
                    shape: StadiumBorder(
                      side: BorderSide(
                        color:
                            criteria.value.roomType == kind.value
                                ? CategoryStyle.service.accent(context)
                                : t.border,
                      ),
                    ),
                    onSelected:
                        (on) =>
                            criteria.value = criteria.value.copyWith(
                              roomType: on ? kind.value : 'All',
                            ),
                  ),
                ),
            ],
          ),
        ),
        bar,
      ],
    );
  }

  Widget _empty() {
    if (_failed) {
      return LvEmptyState(
        icon: Icons.wifi_off_outlined,
        title: "Couldn't load listings",
        message: 'Check your connection and try again.',
        action: LvButton(label: 'Try again', onPressed: _load),
      );
    }
    final narrowed =
        widget.criteria.value.isActive || widget.search.text.trim().isNotEmpty;
    if (!narrowed) {
      return const LvEmptyState(
        icon: Icons.home_work_outlined,
        title: 'Nothing here yet',
        message: 'New listings appear here as people post them.',
      );
    }
    return LvEmptyState(
      icon: Icons.search_off,
      title: 'No matches',
      message:
          _hasMore
              ? 'None of the newest listings match. Show more, or widen your search.'
              : 'Try a wider budget or fewer filters.',
      action: LvButton(
        label: 'Clear search and filters',
        style: LvButtonStyle.secondary,
        onPressed: () async {
          widget.search.clear();
          widget.criteria.value = FilterCriteria.empty;
        },
      ),
    );
  }
}
