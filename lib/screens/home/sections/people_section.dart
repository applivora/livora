import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:buddy/screens/home/flatmates_page.dart' show ownerOf;
import 'package:buddy/services/vibe_match_service.dart';
import 'package:buddy/services/vibe_profile_service.dart';
import 'package:buddy/widgets/listing/listing_browser.dart';
import 'package:buddy/widgets/listing/listing_card.dart';
import 'package:buddy/widgets/livora/lv_section.dart';
import 'package:buddy/widgets/vibe/vibe_match_badge.dart';

/// Best five vibe matches. Hidden until the user has a vibe and matches.
class PeopleSection extends StatefulWidget {
  final VoidCallback onSeeAll;

  const PeopleSection({super.key, required this.onSeeAll});

  @override
  State<PeopleSection> createState() => _PeopleSectionState();
}

class _PeopleSectionState extends State<PeopleSection> {
  VibeProfile? _mine;
  List<(Listing, VibeProfile)> _top = [];

  @override
  void initState() {
    super.initState();
    VibeProfileService().changes.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    VibeProfileService().changes.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final service = VibeProfileService();
      final mine = await service.mine();
      if (mine == null) {
        if (mounted) setState(() => _mine = null);
        return;
      }
      final me = FirebaseAuth.instance.currentUser?.uid;
      final people = <String, Listing>{};
      for (final d in (await loadListings('flatmate')).data) {
        final owner = ownerOf(d);
        if (owner.isNotEmpty && owner != me) people.putIfAbsent(owner, () => d);
      }
      final vibes = await service.fetchMany(people.keys);
      final scored = [
        for (final MapEntry(key: owner, value: d) in people.entries)
          if (vibes[owner] case final theirs?)
            if (vibeScore(mine, theirs) case final score?) (score, d, theirs),
      ]..sort((a, b) => b.$1.compareTo(a.$1));
      if (!mounted) return;
      setState(() {
        _mine = mine;
        _top = [for (final s in scored.take(5)) (s.$2, s.$3)];
      });
    } catch (e) {
      debugPrint('Could not load matches: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final mine = _mine;
    if (mine == null || _top.isEmpty) return const SizedBox.shrink();
    return LvSection(
      title: "People you'd click with",
      action: 'See all',
      onAction: widget.onSeeAll,
      child: LvRail(
        children: [
          for (final (d, theirs) in _top)
            ListingCard(
              category: 'flatmate',
              data: d,
              small: true,
              badge: VibeMatchBadge(mine: mine, theirs: theirs, compact: true),
            ),
        ],
      ),
    );
  }
}
