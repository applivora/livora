import 'package:flutter/material.dart';
import 'package:buddy/config/category_style.dart';
import 'package:buddy/config/livora_tokens.dart';
import 'package:buddy/screens/home/home_nav.dart';
import 'package:buddy/screens/home/pin_search.dart';
import 'package:buddy/widgets/listing/listing_browser.dart';
import 'package:buddy/widgets/livora/lv_search_field.dart';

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
    'hostel': 'PGs & Hostels',
    'service': 'Services',
  };
  final _opened = <String>{};

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.nav,
    builder: (context, _) {
      final t = context.tokens;
      final nav = widget.nav;
      _opened.add(nav.segment);
      return SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                LivoraTokens.space16,
                LivoraTokens.space12,
                LivoraTokens.space16,
                0,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: LvSearchField(
                      controller: nav.search,
                      focusNode: nav.searchFocus,
                      hint: 'Search area, college or office',
                      onMap: () => openPinSearch(context),
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(
              width: double.infinity,
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(
                  horizontal: LivoraTokens.space16,
                  vertical: LivoraTokens.space4,
                ),
                child: Row(
                  children: [
                    for (final e in _segments.entries)
                      Padding(
                        padding: const EdgeInsets.only(
                          right: LivoraTokens.space8,
                        ),
                        child: ChoiceChip(
                          label: Text(e.value),
                          labelStyle: t.body.copyWith(
                            color:
                                nav.segment == e.key
                                    ? t.onPrimary
                                    : t.textPrimary,
                            fontWeight: FontWeight.w600,
                          ),
                          showCheckmark: false,
                          selected: nav.segment == e.key,
                          selectedColor: CategoryStyle.of(e.key).fill,
                          backgroundColor: t.surface,
                          shape: StadiumBorder(
                            side: BorderSide(
                              color:
                                  nav.segment == e.key
                                      ? CategoryStyle.of(e.key).fill
                                      : t.border,
                            ),
                          ),
                          onSelected: (_) => nav.showSegment(e.key),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: IndexedStack(
                index: _segments.keys.toList().indexOf(nav.segment),
                children: [
                  for (final category in _segments.keys)
                    _opened.contains(category)
                        ? ListingBrowser(
                          key: ValueKey(category),
                          category: category,
                          search: nav.search,
                          criteria: nav.criteria(category),
                        )
                        : const SizedBox.shrink(),
                ],
              ),
            ),
          ],
        ),
      );
    },
  );
}
