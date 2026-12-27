import 'package:flutter/material.dart';
import 'package:buddy/config/livora_tokens.dart';
import 'package:buddy/screens/home/home_nav.dart';
import 'package:buddy/screens/home/pin_search.dart';
import 'package:buddy/screens/profile/wishlist_page.dart';
import 'package:buddy/widgets/listing/listing_browser.dart';
import 'package:buddy/widgets/livora/lv_section.dart';

/// Rooms, PGs and services with one search box.
class ExplorePage extends StatefulWidget {
  final HomeNav nav;

  const ExplorePage({super.key, required this.nav});

  @override
  State<ExplorePage> createState() => _ExplorePageState();
}

class _ExplorePageState extends State<ExplorePage> {
  static const _segments = {
    'room': 'Rooms',
    'hostel': 'PGs',
    'service': 'Services',
  };
  static const _titles = {
    'room': 'Rooms',
    'hostel': 'PGs & Hostels',
    'service': 'Services',
  };
  final _opened = <String>{};

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.nav,
    builder: (context, _) {
      final nav = widget.nav;
      _opened.add(nav.segment);
      return IndexedStack(
        index: _segments.keys.toList().indexOf(nav.segment),
        children: [
          for (final category in _segments.keys)
            _opened.contains(category)
                ? ListingBrowser(
                  key: ValueKey(category),
                  category: category,
                  title: _titles[category]!,
                  hint: switch (category) {
                    'hostel' => 'PG name, area or college',
                    'service' => 'Service, name or area',
                    _ => 'Area, college or name',
                  },
                  search: nav.search,
                  // Only the visible field may hold the shared focus
                  focusNode: category == nav.segment ? nav.searchFocus : null,
                  onMap: () => openPinSearch(context),
                  criteria: nav.criteria(category),
                  actions: [
                    LvRoundButton(
                      icon: Icons.bookmark_border,
                      label: 'Wishlist',
                      onPressed:
                          () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const WishlistPage(),
                            ),
                          ),
                    ),
                  ],
                  header: [
                    LvSegments(
                      options: _segments,
                      selected: nav.segment,
                      onChanged: nav.showSegment,
                    ),
                    if (category != 'room')
                      const SizedBox(height: LivoraTokens.space12),
                  ],
                )
                : const SizedBox.shrink(),
        ],
      );
    },
  );
}
