import 'package:flutter/material.dart';
import 'package:buddy/config/livora_tokens.dart';
import 'package:buddy/models/listing_filter.dart';
import 'package:buddy/models/onboarding_draft.dart';
import 'package:buddy/widgets/listing/listing_browser.dart';
import 'package:buddy/widgets/listing/listing_card.dart';
import 'package:buddy/widgets/livora/lv_section.dart';
import 'package:buddy/widgets/livora/lv_skeleton.dart';

/// Sideways row of listings that suit the saved place and budget.
class NearbyListings extends StatefulWidget {
  final String category;
  final OnboardingDraft prefs;
  final String title;
  final bool Function(Listing listing)? where;
  final bool useBudget;

  /// Shown when nothing fits.
  final String emptyMessage;
  final VoidCallback? onSeeAll;

  /// Takes no space unless something fits.
  final bool hideWhenEmpty;

  const NearbyListings({
    super.key,
    required this.category,
    required this.prefs,
    required this.title,
    this.where,
    this.useBudget = true,
    this.emptyMessage = '',
    this.onSeeAll,
    this.hideWhenEmpty = false,
  });

  @override
  State<NearbyListings> createState() => _NearbyListingsState();
}

class _NearbyListingsState extends State<NearbyListings> {
  List<Listing>? _all;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(NearbyListings old) {
    super.didUpdateWidget(old);
    if (old.category != widget.category) {
      _all = null;
      _load();
    }
  }

  Future<void> _load() async {
    final category = widget.category;
    try {
      final page = await loadListings(category);
      if (!mounted || category != widget.category) return;
      setState(() {
        _all = page.data;
        _failed = false;
      });
    } catch (e) {
      debugPrint('Could not load nearby $category: $e');
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final p = widget.prefs;
    final all = _all;
    final found =
        all == null
            ? const <Listing>[]
            : matchingListings(
              widget.category,
              [
                for (final d in all)
                  if (widget.where?.call(d) ?? true) d,
              ],
              lat: p.lat,
              lng: p.lng,
              cityId: p.cityId == 'other' ? null : p.cityId,
              budgetMax: widget.useBudget ? p.budgetMax : null,
            ).take(10).toList();
    if (widget.hideWhenEmpty && found.isEmpty) return const SizedBox.shrink();
    return LvSection(
      title: widget.title,
      action: widget.onSeeAll == null ? null : 'See all',
      onAction: widget.onSeeAll,
      child:
          _failed && all == null
              ? Row(
                children: [
                  Expanded(child: Text("Couldn't load these.", style: t.body)),
                  TextButton(
                    onPressed: () {
                      setState(() => _failed = false);
                      _load();
                    },
                    child: const Text('Try again'),
                  ),
                ],
              )
              : all == null
              ? const LvSkeleton(height: 260)
              : found.isEmpty
              ? Text(
                widget.emptyMessage,
                style: t.body.copyWith(color: t.textSecondary),
              )
              : LvRail(
                children: [
                  for (final d in found)
                    ListingCard(
                      category: widget.category,
                      data: d,
                      small: true,
                    ),
                ],
              ),
    );
  }
}
