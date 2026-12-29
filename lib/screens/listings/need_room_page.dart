import 'dart:ui' show FontFeature, ImageFilter;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/cupertino.dart' show CupertinoSwitch;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:buddy/main.dart';
import 'package:buddy/services/optimized_data_service.dart';
import 'package:buddy/services/verification_service.dart';
import 'package:buddy/widgets/common/room_ui.dart';

enum RoomSort { recommended, priceLow, priceHigh, soonest }

extension on RoomSort {
  String get label => switch (this) {
    RoomSort.recommended => 'Recommended',
    RoomSort.priceLow => 'Price: Low to High',
    RoomSort.priceHigh => 'Price: High to Low',
    RoomSort.soonest => 'Available Soonest',
  };
}

/// Filter state for the Rooms list. Empty strings mean "Any".
class RoomFilters {
  String type = '';
  String size = '';
  String openTo = '';
  double? maxRent; // null = any
  bool verifiedOnly = false;
  bool attachedBath = false;

  int get activeCount =>
      [
        type.isNotEmpty,
        size.isNotEmpty,
        openTo.isNotEmpty,
        maxRent != null,
        verifiedOnly,
        attachedBath,
      ].where((b) => b).length;

  void reset() {
    type = '';
    size = '';
    openTo = '';
    maxRent = null;
    verifiedOnly = false;
    attachedBath = false;
  }
}

// ---------------------------------------------------------------------------
// Helpers that read a Firestore room document.
// ---------------------------------------------------------------------------

double roomRent(Map<String, dynamic> r) =>
    double.tryParse((r['rent'] ?? r['monthlyRent'] ?? '0').toString()) ?? 0;

List<String> roomAmenities(Map<String, dynamic> r) {
  final f = r['facilities'];
  if (f is Map) {
    return f.entries
        .where((e) => e.value == true || e.value is! bool)
        .map((e) => e.key.toString())
        .toList();
  }
  if (f is List) return f.map((e) => e.toString()).toList();
  return const [];
}

String? roomOwnerId(Map<String, dynamic> r) =>
    (r['userId'] ?? r['uid'] ?? r['ownerId'])?.toString();

/// Bookmarks are stored on users/{uid}.bookmarkedProperties, shared with the
/// details screen.
class RoomBookmarks {
  static DocumentReference<Map<String, dynamic>>? get _doc {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    return uid == null
        ? null
        : FirebaseFirestore.instance.collection('users').doc(uid);
  }

  static Future<Set<String>> load() async {
    final doc = _doc;
    if (doc == null) return {};
    final snap = await doc.get();
    return ((snap.data()?['bookmarkedProperties'] as List?) ?? const [])
        .map((e) => e.toString())
        .toSet();
  }

  static Future<void> set(String id, bool on) async {
    final doc = _doc;
    if (doc == null) return;
    await doc.set({
      'bookmarkedProperties':
          on ? FieldValue.arrayUnion([id]) : FieldValue.arrayRemove([id]),
    }, SetOptions(merge: true));
  }
}

// ---------------------------------------------------------------------------
// Rooms page
// ---------------------------------------------------------------------------

class NeedRoomPage extends StatefulWidget {
  const NeedRoomPage({super.key});

  @override
  State<NeedRoomPage> createState() => _NeedRoomPageState();
}

class _NeedRoomPageState extends State<NeedRoomPage> with RouteAware {
  final OptimizedDataService _dataService = OptimizedDataService();
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scroll = ScrollController();
  final ValueNotifier<bool> _barSolid = ValueNotifier(false);

  List<Map<String, dynamic>> _rooms = [];
  bool _isLoading = true;
  final RoomFilters _filters = RoomFilters();
  RoomSort _sort = RoomSort.recommended;
  Set<String> _saved = {};
  final Map<String, bool> _verified = {};
  bool _verifying = false;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      final solid = _scroll.hasClients && _scroll.offset > 30;
      if (solid != _barSolid.value) _barSolid.value = solid;
    });
    _searchController.addListener(() => setState(() {}));
    _fetchRooms();
    _loadBookmarks();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    routeObserver.subscribe(this, ModalRoute.of(context)!);
  }

  @override
  void didPopNext() {
    // Refresh when returning (e.g. after payment, or a bookmark changed on the
    // details screen).
    _fetchRooms();
    _loadBookmarks();
  }

  @override
  void dispose() {
    routeObserver.unsubscribe(this);
    _searchController.dispose();
    _scroll.dispose();
    _barSolid.dispose();
    super.dispose();
  }

  Future<void> _fetchRooms({bool forceRefresh = false}) async {
    if (_rooms.isEmpty) setState(() => _isLoading = true);
    try {
      final result = await _dataService.getRoomsPaginated(
        pageSize: 50,
        filters: const {},
        forceRefresh: forceRefresh,
      );
      if (result.hasError && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(result.error ?? 'Failed to load rooms')),
        );
      }
      if (!mounted) return;
      setState(() {
        _rooms = result.data;
        _isLoading = false;
      });
      if (_filters.verifiedOnly) _loadVerification();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _rooms = [];
        _isLoading = false;
      });
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Failed to load rooms: $e')));
    }
  }

  Future<void> _loadBookmarks() async {
    try {
      final saved = await RoomBookmarks.load();
      if (mounted) setState(() => _saved = saved);
    } catch (_) {}
  }

  Future<void> _toggleSaved(String id) async {
    final on = !_saved.contains(id);
    HapticFeedback.lightImpact();
    setState(() => on ? _saved.add(id) : _saved.remove(id));
    try {
      await RoomBookmarks.set(id, on);
    } catch (e) {
      if (!mounted) return;
      setState(() => on ? _saved.remove(id) : _saved.add(id));
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not update bookmark')),
      );
    }
  }

  /// Loads verification status for every owner (used by "Verified owners only").
  Future<void> _loadVerification() async {
    final ids =
        _rooms
            .map(roomOwnerId)
            .whereType<String>()
            .where((id) => id.isNotEmpty && !_verified.containsKey(id))
            .toSet();
    if (ids.isEmpty || _verifying) return;
    setState(() => _verifying = true);
    await Future.wait(
      ids.map((id) async {
        try {
          final s = await VerificationService()
              .getVerificationStatusStream(id)
              .first
              .timeout(const Duration(seconds: 8));
          _verified[id] = s.isVerified;
        } catch (_) {
          _verified[id] = false;
        }
      }),
    );
    if (mounted) setState(() => _verifying = false);
  }

  // ----- filtering ----------------------------------------------------------

  ({double min, double max}) get _rentRange {
    final rents = _rooms.map(roomRent).where((r) => r > 0);
    if (rents.isEmpty) return (min: 0, max: 50000);
    final lo = (rents.reduce((a, b) => a < b ? a : b) / 1000).floor() * 1000.0;
    var hi = (rents.reduce((a, b) => a > b ? a : b) / 1000).ceil() * 1000.0;
    if (hi <= lo) hi = lo + 1000;
    return (min: lo, max: hi);
  }

  List<Map<String, dynamic>> get _visibleRooms {
    final words =
        _searchController.text
            .toLowerCase()
            .split(RegExp(r'\s+'))
            .where((w) => w.isNotEmpty)
            .toList();
    final f = _filters;
    final list =
        _rooms.where((r) {
          if (words.isNotEmpty) {
            final hay =
                [
                  r['title'],
                  r['location'],
                  r['roomType'],
                  r['flatSize'],
                  r['furnishing'],
                  RoomUi.openTo(r['genderComposition']?.toString()),
                  ...roomAmenities(r),
                ].whereType<Object>().join(' ').toLowerCase();
            if (!words.every(hay.contains)) return false;
          }
          if (f.type.isNotEmpty &&
              !(r['roomType'] ?? '').toString().toLowerCase().contains(
                f.type.toLowerCase(),
              )) {
            return false;
          }
          if (f.size.isNotEmpty &&
              (r['flatSize'] ?? '').toString().toUpperCase().replaceAll(
                    ' ',
                    '',
                  ) !=
                  f.size) {
            return false;
          }
          if (f.openTo.isNotEmpty &&
              RoomUi.openTo(r['genderComposition']?.toString()) != f.openTo) {
            return false;
          }
          if (f.maxRent != null && roomRent(r) > f.maxRent!) return false;
          if (f.attachedBath && r['hasAttachedBathroom'] != true) return false;
          if (f.verifiedOnly &&
              !_verifying &&
              _verified[roomOwnerId(r)] != true) {
            return false;
          }
          return true;
        }).toList();

    int byDate(Map<String, dynamic> a, Map<String, dynamic> b) {
      final da = RoomUi.parseDate(a['availableFromDate']) ?? DateTime(9999);
      final db = RoomUi.parseDate(b['availableFromDate']) ?? DateTime(9999);
      return da.compareTo(db);
    }

    switch (_sort) {
      case RoomSort.priceLow:
        list.sort((a, b) => roomRent(a).compareTo(roomRent(b)));
      case RoomSort.priceHigh:
        list.sort((a, b) => roomRent(b).compareTo(roomRent(a)));
      case RoomSort.soonest:
        list.sort(byDate);
      case RoomSort.recommended:
        break;
    }
    return list;
  }

  void _clearAll() {
    setState(() {
      _filters.reset();
      _searchController.clear();
    });
  }

  void _openRoom(Map<String, dynamic> room) {
    Navigator.pushNamed(
      context,
      '/propertyDetails',
      arguments: {'propertyId': room['id']},
    );
  }

  // ----- UI -------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final rooms = _visibleRooms;
    final topInset = MediaQuery.of(context).padding.top;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        Navigator.of(context).pushNamedAndRemoveUntil('/home', (r) => false);
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light.copyWith(
          statusBarColor: Colors.transparent,
          systemNavigationBarColor: Colors.black,
        ),
        child: Scaffold(
          backgroundColor: RoomUi.bg,
          body: Stack(
            children: [
              RefreshIndicator(
                onRefresh: () => _fetchRooms(forceRefresh: true),
                color: RoomUi.tint,
                backgroundColor: RoomUi.card,
                edgeOffset: topInset + 54,
                child: CustomScrollView(
                  controller: _scroll,
                  physics: const AlwaysScrollableScrollPhysics(),
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  slivers: [
                    SliverPadding(
                      padding: EdgeInsets.fromLTRB(18, topInset + 4, 18, 0),
                      sliver: SliverToBoxAdapter(child: _buildHeader(rooms)),
                    ),
                    if (_isLoading || (_filters.verifiedOnly && _verifying))
                      const SliverFillRemaining(
                        hasScrollBody: false,
                        child: Center(child: CircularProgressIndicator()),
                      )
                    else if (rooms.isEmpty)
                      SliverToBoxAdapter(
                        child: RoomsEmptyState(
                          icon: Icons.search,
                          title: 'No Rooms Found',
                          message:
                              'Try another area, or clear your search and filters.',
                          action: 'Clear All',
                          onAction: _clearAll,
                        ),
                      )
                    else
                      SliverPadding(
                        padding: const EdgeInsets.symmetric(horizontal: 18),
                        sliver: SliverList.builder(
                          itemCount: rooms.length,
                          itemBuilder: (context, i) {
                            final r = rooms[i];
                            final id = r['id'].toString();
                            return RoomListingCard(
                              key: ValueKey(id),
                              room: r,
                              saved: _saved.contains(id),
                              onSave: () => _toggleSaved(id),
                              onOpen: () => _openRoom(r),
                            );
                          },
                        ),
                      ),
                    // Space for the floating tab bar (the home Scaffold uses
                    // extendBody, so padding.bottom already includes it).
                    SliverToBoxAdapter(
                      child: SizedBox(
                        height: 24 + MediaQuery.of(context).padding.bottom,
                      ),
                    ),
                  ],
                ),
              ),
              _buildTopBar(topInset),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTopBar(double topInset) {
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      height: topInset + 54,
      child: ValueListenableBuilder<bool>(
        valueListenable: _barSolid,
        builder:
            (context, solid, _) => Stack(
              fit: StackFit.expand,
              children: [
                IgnorePointer(
                  child: AnimatedOpacity(
                    opacity: solid ? 1 : 0,
                    duration: const Duration(milliseconds: 220),
                    child: ClipRect(
                      child: BackdropFilter(
                        filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
                        child: const DecoratedBox(
                          decoration: BoxDecoration(
                            color: Color(0xE0000000),
                            border: Border(
                              bottom: BorderSide(
                                color: RoomUi.separator,
                                width: 0.5,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: 70,
                  right: 70,
                  top: topInset + 4,
                  height: 44,
                  child: IgnorePointer(
                    ignoring: !solid,
                    child: AnimatedOpacity(
                      opacity: solid ? 1 : 0,
                      duration: const Duration(milliseconds: 220),
                      child: Semantics(
                        button: true,
                        label: 'Rooms, scroll to top',
                        child: GestureDetector(
                          onTap:
                              () => _scroll.animateTo(
                                0,
                                duration: const Duration(milliseconds: 400),
                                curve: Curves.easeOutCubic,
                              ),
                          child: Center(
                            child: Text(
                              'Rooms',
                              style: RoomUi.body.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  right: 18,
                  top: topInset + 4,
                  child: GlassButtonGroup(
                    children: [
                      GlassIconButton(
                        icon:
                            _saved.isEmpty
                                ? Icons.bookmark_border_rounded
                                : Icons.bookmark_rounded,
                        color: _saved.isEmpty ? Colors.white : RoomUi.tint,
                        tooltip: 'Bookmarks',
                        onPressed: _openBookmarks,
                      ),
                    ],
                  ),
                ),
              ],
            ),
      ),
    );
  }

  Widget _buildHeader(List<Map<String, dynamic>> rooms) {
    final n = rooms.length;
    final active = _filters.activeCount;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 44,
          child: Align(
            alignment: Alignment.centerLeft,
            child: Semantics(
              header: true,
              child: const Text(
                'Rooms',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 34,
                  height: 44 / 34,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.7,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(child: _buildSearchField()),
            const SizedBox(width: 10),
            Stack(
              clipBehavior: Clip.none,
              children: [
                Material(
                  color: RoomUi.fill,
                  shape: const CircleBorder(),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: _openFilters,
                    child: SizedBox(
                      width: 44,
                      height: 44,
                      child: Icon(
                        Icons.tune_rounded,
                        size: 21,
                        color: Colors.white,
                        semanticLabel:
                            active > 0 ? 'Filters, $active active' : 'Filters',
                      ),
                    ),
                  ),
                ),
                if (active > 0)
                  Positioned(
                    right: -3,
                    top: -3,
                    child: IgnorePointer(
                      child: Container(
                        constraints: const BoxConstraints(minWidth: 17),
                        height: 17,
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        decoration: BoxDecoration(
                          color: RoomUi.button,
                          borderRadius: BorderRadius.circular(9),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          '$active',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
        SizedBox(
          height: 44,
          child: Row(
            children: [
              Expanded(
                child: Text(
                  _isLoading ? '' : '$n ${n == 1 ? 'room' : 'rooms'}',
                  style: RoomUi.secondary,
                ),
              ),
              _buildSortButton(),
            ],
          ),
        ),
        const SizedBox(height: 4),
      ],
    );
  }

  Widget _buildSearchField() {
    return Container(
      height: 44,
      padding: const EdgeInsets.only(left: 14, right: 4),
      decoration: BoxDecoration(
        color: RoomUi.fill,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Row(
        children: [
          const Icon(Icons.search, size: 20, color: RoomUi.label2),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: _searchController,
              textInputAction: TextInputAction.search,
              cursorColor: RoomUi.tint,
              style: RoomUi.body,
              decoration: const InputDecoration(
                isCollapsed: true,
                border: InputBorder.none,
                hintText: 'Area, amenity or room type',
                hintStyle: TextStyle(color: RoomUi.label2, fontSize: 17),
              ),
            ),
          ),
          if (_searchController.text.isNotEmpty)
            IconButton(
              tooltip: 'Clear search',
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.cancel, size: 18, color: RoomUi.label2),
              onPressed: _searchController.clear,
            ),
        ],
      ),
    );
  }

  Widget _buildSortButton() {
    return PopupMenuButton<RoomSort>(
      tooltip: 'Sort rooms',
      initialValue: _sort,
      color: const Color(0xFF2C2C2E),
      elevation: 12,
      offset: const Offset(0, 44),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      onSelected: (s) => setState(() => _sort = s),
      itemBuilder:
          (context) => [
            for (final s in RoomSort.values)
              PopupMenuItem(
                value: s,
                height: 44,
                child: Row(
                  children: [
                    SizedBox(
                      width: 26,
                      child:
                          s == _sort
                              ? const Icon(
                                Icons.check,
                                size: 17,
                                color: Colors.white,
                              )
                              : null,
                    ),
                    Text(s.label, style: RoomUi.body),
                  ],
                ),
              ),
          ],
      child: SizedBox(
        height: 44,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              _sort.label,
              style: RoomUi.secondary.copyWith(color: RoomUi.tint),
            ),
            const SizedBox(width: 5),
            const Icon(Icons.unfold_more_rounded, size: 16, color: RoomUi.tint),
          ],
        ),
      ),
    );
  }

  void _openBookmarks() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder:
            (_) => _BookmarksPage(
              rooms: _rooms,
              saved: _saved,
              onToggle: _toggleSaved,
              onOpen: _openRoom,
            ),
      ),
    );
  }

  Future<void> _openFilters() async {
    final range = _rentRange;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: RoomUi.card,
      barrierColor: Colors.black54,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
      ),
      builder:
          (sheetContext) => StatefulBuilder(
            builder: (sheetContext, setSheet) {
              void update(VoidCallback fn) {
                setState(fn);
                setSheet(() {});
                if (_filters.verifiedOnly) {
                  _loadVerification().then((_) {
                    if (sheetContext.mounted) setSheet(() {});
                  });
                }
              }

              return _FilterSheet(
                filters: _filters,
                rentMin: range.min,
                rentMax: range.max,
                resultCount: _visibleRooms.length,
                onChanged: update,
                onDone: () => Navigator.pop(sheetContext),
              );
            },
          ),
    );
  }
}

// ---------------------------------------------------------------------------
// Listing card
// ---------------------------------------------------------------------------

class RoomListingCard extends StatelessWidget {
  final Map<String, dynamic> room;
  final bool saved;
  final VoidCallback onSave;
  final VoidCallback onOpen;

  const RoomListingCard({
    super.key,
    required this.room,
    required this.saved,
    required this.onSave,
    required this.onOpen,
  });

  @override
  Widget build(BuildContext context) {
    final title = (room['title'] ?? 'Room').toString();
    final location = (room['location'] ?? '').toString();
    final current = int.tryParse('${room['currentFlatmates'] ?? ''}');
    final max = int.tryParse('${room['maxFlatmates'] ?? ''}');
    final open = (current != null && max != null) ? max - current : null;

    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Material(
        color: RoomUi.card,
        borderRadius: BorderRadius.circular(24),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Stack(
              children: [
                RoomPhotoPager(
                  images: roomPhotos(room),
                  height: 214,
                  onTap: (_) => onOpen(),
                ),
                if (open != null && open > 0)
                  Positioned(
                    left: 12,
                    top: 13,
                    child: _Frosted(
                      radius: 14,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 11),
                        child: SizedBox(
                          height: 28,
                          child: Center(
                            child: Text(
                              '$open ${open == 1 ? 'spot' : 'spots'} open',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                Positioned(
                  right: 8,
                  top: 8,
                  child: Semantics(
                    button: true,
                    toggled: saved,
                    label: 'Save $title',
                    child: GestureDetector(
                      onTap: onSave,
                      behavior: HitTestBehavior.opaque,
                      child: SizedBox(
                        width: 44,
                        height: 44,
                        child: Center(
                          child: _Frosted(
                            radius: 19,
                            child: SizedBox(
                              width: 38,
                              height: 38,
                              child: AnimatedSwitcher(
                                duration: const Duration(milliseconds: 200),
                                transitionBuilder:
                                    (c, a) =>
                                        ScaleTransition(scale: a, child: c),
                                child: Icon(
                                  saved
                                      ? Icons.bookmark_rounded
                                      : Icons.bookmark_border_rounded,
                                  key: ValueKey(saved),
                                  size: 20,
                                  color: saved ? RoomUi.tint : Colors.white,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            InkWell(
              onTap: onOpen,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              OwnerVerified(
                                userId: roomOwnerId(room),
                                builder:
                                    (context, verified) => Text.rich(
                                      TextSpan(
                                        text: title,
                                        children: [
                                          if (verified)
                                            const WidgetSpan(
                                              alignment:
                                                  PlaceholderAlignment.middle,
                                              child: Padding(
                                                padding: EdgeInsets.only(
                                                  left: 5,
                                                ),
                                                child: VerifiedSeal(),
                                              ),
                                            ),
                                        ],
                                      ),
                                      style: RoomUi.body.copyWith(
                                        fontWeight: FontWeight.w600,
                                        height: 24 / 17,
                                      ),
                                    ),
                              ),
                              if (location.isNotEmpty)
                                Text(
                                  location,
                                  style: RoomUi.secondary.copyWith(
                                    fontSize: 14,
                                    height: 19 / 14,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              RoomUi.rupees(roomRent(room)),
                              style: RoomUi.body.copyWith(
                                fontWeight: FontWeight.w600,
                                height: 24 / 17,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                            Text(
                              'per month',
                              style: RoomUi.secondary.copyWith(
                                fontSize: 14,
                                height: 19 / 14,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    const Divider(
                      height: 0.5,
                      thickness: 0.5,
                      color: RoomUi.separator,
                    ),
                    const SizedBox(height: 13),
                    RoomFactsStrip(room: room),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Frosted extends StatelessWidget {
  final double radius;
  final Widget child;
  const _Frosted({required this.radius, required this.child});

  // A translucent fill rather than a live blur: blurs inside list items are
  // expensive to repaint while scrolling on lower-end Android phones.
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: const Color(0xA6141416),
      borderRadius: BorderRadius.circular(radius),
    ),
    child: child,
  );
}

class RoomsEmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;
  final String action;
  final VoidCallback onAction;

  const RoomsEmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    required this.action,
    required this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 56, 24, 0),
      child: Column(
        children: [
          Icon(icon, size: 44, color: RoomUi.label2),
          const SizedBox(height: 14),
          Text(
            title,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 22,
              height: 28 / 22,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 270),
            child: Text(
              message,
              textAlign: TextAlign.center,
              style: RoomUi.secondary,
            ),
          ),
          const SizedBox(height: 10),
          TextButton(
            onPressed: onAction,
            style: TextButton.styleFrom(
              foregroundColor: RoomUi.tint,
              minimumSize: const Size(44, 44),
              textStyle: const TextStyle(fontSize: 17),
            ),
            child: Text(action),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Filter sheet
// ---------------------------------------------------------------------------

class _FilterSheet extends StatelessWidget {
  final RoomFilters filters;
  final double rentMin;
  final double rentMax;
  final int resultCount;
  final void Function(VoidCallback) onChanged;
  final VoidCallback onDone;

  const _FilterSheet({
    required this.filters,
    required this.rentMin,
    required this.rentMax,
    required this.resultCount,
    required this.onChanged,
    required this.onDone,
  });

  @override
  Widget build(BuildContext context) {
    final f = filters;
    final rent = f.maxRent ?? rentMax;
    final n = resultCount;
    Widget label(String text, [String? trailing]) => Padding(
      padding: const EdgeInsets.only(top: 20, bottom: 10),
      child: Row(
        children: [
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          if (trailing != null) Text(trailing, style: RoomUi.secondary),
        ],
      ),
    );

    Widget switchRow(String text, bool value, ValueChanged<bool> set) =>
        MergeSemantics(
          child: InkWell(
            onTap: () => set(!value),
            child: SizedBox(
              height: 52,
              child: Padding(
                padding: const EdgeInsets.only(left: 16, right: 14),
                child: Row(
                  children: [
                    Expanded(child: Text(text, style: RoomUi.body)),
                    CupertinoSwitch(
                      value: value,
                      activeTrackColor: const Color(0xFF30D158),
                      onChanged: set,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Grabber + header
          Center(
            child: Container(
              margin: const EdgeInsets.only(top: 6),
              width: 36,
              height: 5,
              decoration: BoxDecoration(
                color: const Color(0x4DEBEBF5),
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          ),
          SizedBox(
            height: 60,
            child: Stack(
              alignment: Alignment.center,
              children: [
                const Text(
                  'Filters',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    onPressed:
                        f.activeCount == 0 ? null : () => onChanged(f.reset),
                    style: TextButton.styleFrom(
                      foregroundColor: RoomUi.tint,
                      disabledForegroundColor: const Color(0x4DEBEBF5),
                      padding: EdgeInsets.zero,
                      minimumSize: const Size(44, 44),
                      textStyle: const TextStyle(fontSize: 17),
                    ),
                    child: const Text('Reset'),
                  ),
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: Material(
                    color: RoomUi.fill,
                    shape: const CircleBorder(),
                    child: IconButton(
                      tooltip: 'Close filters',
                      icon: const Icon(
                        Icons.close_rounded,
                        size: 20,
                        color: Colors.white,
                      ),
                      onPressed: onDone,
                    ),
                  ),
                ),
              ],
            ),
          ),

          label(
            'Monthly rent',
            f.maxRent == null ? 'Any' : 'Up to ${RoomUi.rupees(rent)}',
          ),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 5,
              activeTrackColor: RoomUi.tint,
              inactiveTrackColor: const Color(0x66787880),
              thumbColor: Colors.white,
              overlayShape: SliderComponentShape.noOverlay,
              thumbShape: const RoundSliderThumbShape(
                enabledThumbRadius: 14,
                elevation: 3,
              ),
            ),
            child: Slider(
              min: rentMin,
              max: rentMax,
              divisions: ((rentMax - rentMin) / 500).round().clamp(1, 1000),
              value: rent.clamp(rentMin, rentMax),
              semanticFormatterCallback:
                  (v) => v >= rentMax ? 'Any' : 'Up to ${RoomUi.rupees(v)}',
              onChanged:
                  (v) => onChanged(() => f.maxRent = v >= rentMax ? null : v),
            ),
          ),

          label('Room type'),
          SegmentedPicker(
            options: const {
              '': 'Any',
              'Private': 'Private',
              'Shared': 'Shared',
            },
            value: f.type,
            onChanged: (v) => onChanged(() => f.type = v),
          ),
          label('Flat size'),
          SegmentedPicker(
            options: const {
              '': 'Any',
              '1RK': '1RK',
              '1BHK': '1BHK',
              '2BHK': '2BHK',
              '3BHK': '3BHK',
            },
            value: f.size,
            onChanged: (v) => onChanged(() => f.size = v),
          ),
          label('Open to'),
          SegmentedPicker(
            options: const {
              '': 'Any',
              'Men': 'Men',
              'Women': 'Women',
              'Mixed': 'Mixed',
            },
            value: f.openTo,
            onChanged: (v) => onChanged(() => f.openTo = v),
          ),

          const SizedBox(height: 22),
          Container(
            decoration: BoxDecoration(
              color: RoomUi.card2,
              borderRadius: BorderRadius.circular(20),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                switchRow(
                  'Verified owners only',
                  f.verifiedOnly,
                  (v) => onChanged(() => f.verifiedOnly = v),
                ),
                const Divider(
                  height: 0.5,
                  thickness: 0.5,
                  indent: 16,
                  color: RoomUi.separator,
                ),
                switchRow(
                  'Attached bathroom',
                  f.attachedBath,
                  (v) => onChanged(() => f.attachedBath = v),
                ),
              ],
            ),
          ),

          const SizedBox(height: 22),
          SizedBox(
            height: 50,
            child: ElevatedButton(
              onPressed: onDone,
              style: ElevatedButton.styleFrom(
                backgroundColor: RoomUi.button,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: const StadiumBorder(),
                textStyle: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                ),
              ),
              child: Text(
                n == 0
                    ? 'No Rooms Match'
                    : 'Show $n ${n == 1 ? 'Room' : 'Rooms'}',
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// iOS-style segmented control with a sliding thumb.
class SegmentedPicker extends StatelessWidget {
  final Map<String, String> options;
  final String value;
  final ValueChanged<String> onChanged;

  const SegmentedPicker({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final keys = options.keys.toList();
    final index = keys.indexOf(value).clamp(0, keys.length - 1);
    return Container(
      height: 36,
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: RoomUi.fill,
        borderRadius: BorderRadius.circular(18),
      ),
      child: LayoutBuilder(
        builder: (context, c) {
          final w = c.maxWidth / keys.length;
          return Stack(
            children: [
              AnimatedPositioned(
                duration: const Duration(milliseconds: 320),
                curve: Curves.easeOutCubic,
                left: w * index,
                top: 0,
                bottom: 0,
                width: w,
                child: Container(
                  decoration: BoxDecoration(
                    color: const Color(0xFF636366),
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x38000000),
                        blurRadius: 6,
                        offset: Offset(0, 2),
                      ),
                    ],
                  ),
                ),
              ),
              Row(
                children: [
                  for (int i = 0; i < keys.length; i++)
                    Expanded(
                      child: Semantics(
                        selected: i == index,
                        button: true,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () {
                            HapticFeedback.selectionClick();
                            onChanged(keys[i]);
                          },
                          child: Center(
                            child: Text(
                              options[keys[i]]!,
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 14,
                                fontWeight:
                                    i == index
                                        ? FontWeight.w600
                                        : FontWeight.w500,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Bookmarks
// ---------------------------------------------------------------------------

class _BookmarksPage extends StatefulWidget {
  final List<Map<String, dynamic>> rooms;
  final Set<String> saved;
  final Future<void> Function(String id) onToggle;
  final void Function(Map<String, dynamic> room) onOpen;

  const _BookmarksPage({
    required this.rooms,
    required this.saved,
    required this.onToggle,
    required this.onOpen,
  });

  @override
  State<_BookmarksPage> createState() => _BookmarksPageState();
}

class _BookmarksPageState extends State<_BookmarksPage> {
  /// Bookmarked rooms that weren't in the loaded list (e.g. beyond the first
  /// page), fetched directly by id.
  final List<Map<String, dynamic>> _extra = [];
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _fetchMissing();
  }

  Future<void> _fetchMissing() async {
    final loaded = widget.rooms.map((r) => r['id'].toString()).toSet();
    final missing = widget.saved.where((id) => !loaded.contains(id)).toList();
    if (missing.isEmpty) return;
    setState(() => _loading = true);
    final col = FirebaseFirestore.instance.collection('listings');
    final docs = await Future.wait(
      missing.map(
        (id) => col
            .doc(id)
            .get()
            .then<DocumentSnapshot<Map<String, dynamic>>?>((d) => d)
            .catchError((_) => null),
      ),
    );
    if (!mounted) return;
    setState(() {
      for (final d in docs) {
        final data = d?.data();
        if (d == null || data == null || data['visibility'] == false) continue;
        _extra.add({...data, 'id': d.id, 'key': d.id});
      }
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final list =
        [
          ...widget.rooms,
          ..._extra,
        ].where((r) => widget.saved.contains(r['id'].toString())).toList();
    final n = list.length;
    final topInset = MediaQuery.of(context).padding.top;

    return Scaffold(
      backgroundColor: RoomUi.bg,
      body: Stack(
        children: [
          ListView(
            padding: EdgeInsets.fromLTRB(18, topInset + 62, 18, 44),
            children: [
              if (n > 0)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    '$n ${n == 1 ? 'room' : 'rooms'}',
                    style: RoomUi.secondary,
                  ),
                ),
              if (n == 0 && _loading)
                const Padding(
                  padding: EdgeInsets.only(top: 80),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (n == 0)
                RoomsEmptyState(
                  icon: Icons.bookmark_border_rounded,
                  title: 'No Bookmarks Yet',
                  message: 'Tap the bookmark on any room to keep it here.',
                  action: 'Browse Rooms',
                  onAction: () => Navigator.pop(context),
                )
              else
                for (final r in list)
                  RoomListingCard(
                    key: ValueKey(r['id']),
                    room: r,
                    saved: true,
                    onSave: () async {
                      await widget.onToggle(r['id'].toString());
                      if (mounted) setState(() {});
                    },
                    onOpen: () => widget.onOpen(r),
                  ),
            ],
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: topInset + 54,
            child: ClipRect(
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
                child: Container(
                  color: const Color(0xE0000000),
                  padding: EdgeInsets.fromLTRB(18, topInset + 4, 18, 6),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Semantics(
                        header: true,
                        child: Text(
                          'Bookmarks',
                          style: RoomUi.body.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: GlassButtonGroup(
                          children: [
                            GlassIconButton(
                              icon: Icons.arrow_back_ios_new_rounded,
                              tooltip: 'Back to Rooms',
                              onPressed: () => Navigator.pop(context),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
