import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:buddy/config/category_style.dart';
import 'package:buddy/config/livora_tokens.dart';
import 'package:buddy/models/filter_criteria.dart';
import 'package:buddy/models/listing_filter.dart';
import 'package:buddy/models/listing_view.dart';
import 'package:buddy/models/service_types.dart';
import 'package:buddy/models/sharing_types.dart';
import 'package:buddy/services/bundle_service.dart';
import 'package:buddy/services/optimized_data_service.dart';
import 'package:buddy/widgets/common/active_filter_bar.dart';
import 'package:buddy/widgets/common/advanced_filter_bottom_sheet.dart';
import 'package:buddy/widgets/ios_tab_bar.dart';
import 'package:buddy/widgets/listing/listing_card.dart';
import 'package:buddy/widgets/livora/lv_button.dart';
import 'package:buddy/widgets/livora/lv_empty_state.dart';
import 'package:buddy/widgets/livora/lv_search_field.dart';
import 'package:buddy/widgets/livora/lv_section.dart';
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

/// How results can be ordered. Prices of services use different units, so they
/// cannot be compared.
const _sortsOf = {
  'room': {
    'rec': 'Recommended',
    'low': 'Price: low to high',
    'high': 'Price: high to low',
    'soon': 'Available soonest',
  },
  'hostel': {
    'rec': 'Recommended',
    'low': 'Price: low to high',
    'high': 'Price: high to low',
  },
  'service': {'rec': 'Recommended', 'open': 'Open now first'},
  'flatmate': {
    'rec': 'Recommended',
    'low': 'Budget: low to high',
    'high': 'Budget: high to low',
    'soon': 'Moving in soonest',
  },
};

/// Orders [sort], or null for the recommended order. Unknowns go last.
Comparator<Listing>? sortBy(String category, String sort, DateTime now) {
  int last<T extends Object>(T? a, T? b, int Function(T, T) compare) =>
      a == null || b == null
          ? (a == null ? 1 : 0) - (b == null ? 1 : 0)
          : compare(a, b);
  num? price(Listing d) => priceRangeOf(category, d)?.$1;
  return switch (sort) {
    'low' => (a, b) => last(price(a), price(b), (x, y) => x.compareTo(y)),
    'high' => (a, b) => last(price(a), price(b), (x, y) => y.compareTo(x)),
    'soon' =>
      (a, b) => last(
        soonest(category, a, now),
        soonest(category, b, now),
        // Anything already free is equally soon
        (x, y) =>
            (x.isBefore(now) ? now : x).compareTo(y.isBefore(now) ? now : y),
      ),
    'open' =>
      (a, b) =>
          (openStatus(a, now)?.open ?? false ? 0 : 1) -
          (openStatus(b, now)?.open ?? false ? 0 : 1),
    _ => null,
  };
}

/// A whole list page: large title, search, filters, order and results.
class ListingBrowser extends StatefulWidget {
  final String category;
  final String title;
  final String hint;
  final TextEditingController search;
  final FocusNode? focusNode;
  final VoidCallback? onMap;

  /// Buttons on the line of the title.
  final List<Widget> actions;
  final ValueNotifier<FilterCriteria> criteria;

  /// Scrolls away with the results.
  final List<Widget> header;
  final Comparator<Listing>? compare;
  final Widget? Function(Listing listing)? badgeFor;
  final ValueChanged<List<Listing>>? onLoaded;

  /// Replaces Firestore in tests.
  @visibleForTesting
  final List<Listing>? sample;

  const ListingBrowser({
    super.key,
    required this.category,
    required this.title,
    required this.hint,
    required this.search,
    this.focusNode,
    this.onMap,
    this.actions = const [],
    required this.criteria,
    this.header = const [],
    this.compare,
    this.badgeFor,
    this.onLoaded,
    this.sample,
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
  String _sort = 'rec';
  final _scroll = ScrollController();
  final _scrolled = ValueNotifier(false);

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() => _scrolled.value = _scroll.offset > 34);
    _load();
  }

  @override
  void dispose() {
    _scroll.dispose();
    _scrolled.dispose();
    super.dispose();
  }

  Future<void> _load({bool more = false}) async {
    if (widget.sample case final sample?) {
      _all = sample;
      _loading = false;
      return;
    }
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
    final compare =
        sortBy(widget.category, _sort, DateTime.now()) ?? widget.compare;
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
      final top = MediaQuery.paddingOf(context).top;
      final list = RefreshIndicator(
        onRefresh: _refresh,
        edgeOffset: top,
        child: CustomScrollView(
          controller: _scroll,
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverPadding(
              padding: EdgeInsets.fromLTRB(
                LivoraTokens.space16,
                top + LivoraTokens.space8,
                LivoraTokens.space16,
                LivoraTokens.space4,
              ),
              sliver: SliverList.list(children: _top(results.length)),
            ),
            if (_loading)
              SliverPadding(
                padding: const EdgeInsets.symmetric(
                  horizontal: LivoraTokens.space16,
                ),
                sliver: SliverList.list(
                  children: const [
                    LvSkeleton(height: 340),
                    SizedBox(height: LivoraTokens.space16),
                    LvSkeleton(height: 340),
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
                  separatorBuilder: (_, __) => const SizedBox(height: 20),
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
      return Stack(children: [list, _bar(top)]);
    },
  );

  /// Covers the status bar once the title has scrolled away.
  Widget _bar(double top) => Positioned(
    top: 0,
    left: 0,
    right: 0,
    child: ValueListenableBuilder(
      valueListenable: _scrolled,
      builder: (context, on, _) {
        final t = context.tokens;
        return IgnorePointer(
          ignoring: !on,
          child: AnimatedOpacity(
            opacity: on ? 1 : 0,
            duration: context.motion(LivoraTokens.tapMotion),
            child: ExcludeSemantics(
              child: GestureDetector(
                onTap:
                    () => _scroll.animateTo(
                      0,
                      duration: LivoraTokens.pageMotion,
                      curve: Curves.easeOut,
                    ),
                child: Container(
                  padding: EdgeInsets.fromLTRB(16, top + 11, 16, 11),
                  decoration: BoxDecoration(
                    color: t.bg.withValues(alpha: 0.94),
                    border: Border(bottom: BorderSide(color: t.border)),
                  ),
                  child: Text(
                    widget.title,
                    style: t.heading,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ),
          ),
        );
      },
    ),
  );

  List<Widget> _top(int found) {
    final t = context.tokens;
    final sorts = _sortsOf[widget.category]!;
    final noun = switch (widget.category) {
      'hostel' => 'PG',
      'service' => 'service',
      'flatmate' => 'flatmate',
      _ => 'room',
    };
    return [
      Row(
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text(
                widget.title,
                style: t.largeTitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
          ...widget.actions,
        ],
      ),
      const SizedBox(height: LivoraTokens.space8),
      Row(
        children: [
          Expanded(
            child: LvSearchField(
              controller: widget.search,
              focusNode: widget.focusNode,
              hint: widget.hint,
              onMap: widget.onMap,
            ),
          ),
          const SizedBox(width: LivoraTokens.space8),
          LvRoundButton(
            icon: Icons.tune,
            label: 'Filters',
            count: widget.criteria.value.activeCount,
            onPressed:
                () => AdvancedFilterBottomSheet.show(
                  context: context,
                  initialCriteria: widget.criteria.value,
                  category: widget.category,
                  onApply: (c) => widget.criteria.value = c,
                ),
          ),
        ],
      ),
      const SizedBox(height: LivoraTokens.space12),
      ...widget.header,
      _filters(),
      Row(
        children: [
          Expanded(
            child:
                _loading || _failed
                    ? const SizedBox()
                    : Semantics(
                      liveRegion: true,
                      child: Text(
                        '$found${_hasMore ? '+' : ''} $noun${found == 1 && !_hasMore ? '' : 's'}',
                        style: t.body.copyWith(color: t.textSecondary),
                      ),
                    ),
          ),
          PopupMenuButton<String>(
            tooltip: 'Change order',
            initialValue: _sort,
            color: t.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(LivoraTokens.space16),
            ),
            position: PopupMenuPosition.under,
            onSelected: (v) => setState(() => _sort = v),
            itemBuilder:
                (_) => [
                  for (final e in sorts.entries)
                    CheckedPopupMenuItem(
                      value: e.key,
                      checked: e.key == _sort,
                      child: Text(e.value, style: t.row),
                    ),
                ],
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: LivoraTokens.minTouch,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    sorts[_sort]!,
                    style: t.body.copyWith(color: t.primaryText),
                  ),
                  const SizedBox(width: LivoraTokens.space4),
                  Icon(Icons.unfold_more, size: 18, color: t.primaryText),
                ],
              ),
            ),
          ),
        ],
      ),
    ];
  }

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
    );
    final now = criteria.value;
    // Icon, label, whether it is on, and the filters after a tap
    final quick = <(IconData, String, bool, FilterCriteria)>[
      if (widget.category == 'service')
        for (final kind in serviceKinds)
          (
            serviceIcon(kind.value),
            kind.label,
            now.roomType == kind.value,
            now.copyWith(
              roomType: now.roomType == kind.value ? 'All' : kind.value,
            ),
          ),
      if (widget.category == 'hostel') ...[
        for (final (icon, label, value) in const [
          (Icons.woman, 'For women', 'Female'),
          (Icons.man, 'For men', 'Male'),
        ])
          (
            icon,
            label,
            now.genderPreference == value,
            now.copyWith(
              genderPreference: now.genderPreference == value ? 'All' : value,
            ),
          ),
        for (final type in sharingTypes)
          (
            type.id == 'single' ? Icons.bed_outlined : Icons.group_outlined,
            type.label,
            now.roomType == type.roomTypeKey,
            now.copyWith(
              roomType:
                  now.roomType == type.roomTypeKey ? 'All' : type.roomTypeKey,
            ),
          ),
      ],
    ];
    if (quick.isEmpty) return bar;
    final t = context.tokens;
    final style = CategoryStyle.of(widget.category);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final (icon, label, on, next) in quick)
                Padding(
                  padding: const EdgeInsets.only(right: LivoraTokens.space8),
                  child: ChoiceChip(
                    label: Text(label),
                    avatar: Icon(icon, color: style.accent(context)),
                    showCheckmark: false,
                    labelStyle: t.body,
                    backgroundColor: t.surface,
                    selectedColor: style.tint(context),
                    selected: on,
                    shape: StadiumBorder(
                      side: BorderSide(
                        color: on ? style.accent(context) : t.border,
                      ),
                    ),
                    onSelected: (_) => criteria.value = next,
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
