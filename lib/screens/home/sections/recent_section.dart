import 'package:flutter/material.dart';
import 'package:buddy/services/recently_viewed.dart';
import 'package:buddy/widgets/listing/listing_card.dart';
import 'package:buddy/widgets/livora/lv_section.dart';

/// Places this person opened before. Hidden until there are some.
class RecentSection extends StatefulWidget {
  const RecentSection({super.key});

  @override
  State<RecentSection> createState() => _RecentSectionState();
}

class _RecentSectionState extends State<RecentSection> {
  List<(String, Map<String, dynamic>)> _recent = const [];

  @override
  void initState() {
    super.initState();
    RecentlyViewed.changes.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    RecentlyViewed.changes.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final recent = await RecentlyViewed.load();
    if (mounted) setState(() => _recent = recent);
  }

  @override
  Widget build(BuildContext context) =>
      _recent.isEmpty
          ? const SizedBox.shrink()
          : LvSection(
            title: 'Pick up where you left off',
            child: LvRail(
              children: [
                for (final (category, data) in _recent)
                  ListingCard(category: category, data: data, small: true),
              ],
            ),
          );
}
