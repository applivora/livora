import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:buddy/config/livora_tokens.dart';
import 'package:buddy/screens/home/home_nav.dart';
import 'package:buddy/services/vibe_match_service.dart';
import 'package:buddy/services/vibe_profile_service.dart';
import 'package:buddy/widgets/listing/listing_browser.dart';
import 'package:buddy/widgets/livora/lv_search_field.dart';
import 'package:buddy/widgets/vibe/vibe_match_badge.dart';

String ownerOf(Listing d) => '${d['userId'] ?? d['uid'] ?? ''}';

/// People looking for a flatmate, best vibe match first.
class FlatmatesPage extends StatefulWidget {
  final HomeNav nav;

  const FlatmatesPage({super.key, required this.nav});

  @override
  State<FlatmatesPage> createState() => _FlatmatesPageState();
}

class _FlatmatesPageState extends State<FlatmatesPage> {
  List<Listing> _people = [];
  VibeProfile? _mine;
  Map<String, VibeProfile?> _vibes = {};
  bool _checked = false;

  @override
  void initState() {
    super.initState();
    VibeProfileService().changes.addListener(_loadVibes);
  }

  @override
  void dispose() {
    VibeProfileService().changes.removeListener(_loadVibes);
    super.dispose();
  }

  Future<void> _loadVibes() async {
    try {
      final service = VibeProfileService();
      final mine = await service.mine();
      final vibes =
          mine == null
              ? <String, VibeProfile?>{}
              : await service.fetchMany(_people.map(ownerOf));
      if (!mounted) return;
      setState(() {
        _mine = mine;
        _vibes = vibes;
        _checked = true;
      });
    } catch (e) {
      debugPrint('Could not load vibe matches: $e');
    }
  }

  VibeProfile? _vibeOf(Listing d) {
    final owner = ownerOf(d);
    return owner == FirebaseAuth.instance.currentUser?.uid
        ? null
        : _vibes[owner];
  }

  int _score(Listing d) {
    final mine = _mine;
    final theirs = _vibeOf(d);
    if (mine == null || theirs == null) return -1;
    return vibeScore(mine, theirs) ?? -1;
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    bottom: false,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            LivoraTokens.space16,
            LivoraTokens.space12,
            LivoraTokens.space16,
            0,
          ),
          child: LvSearchField(
            controller: widget.nav.flatmateSearch,
            hint: 'Search by area or name',
          ),
        ),
        Expanded(
          child: ListingBrowser(
            category: 'flatmate',
            search: widget.nav.flatmateSearch,
            criteria: widget.nav.criteria('flatmate'),
            header: [if (_checked && _mine == null) const VibeInvite()],
            compare:
                _mine == null ? null : (a, b) => _score(b).compareTo(_score(a)),
            badgeFor: (d) {
              final mine = _mine;
              final theirs = _vibeOf(d);
              return mine == null || theirs == null
                  ? null
                  : VibeMatchBadge(mine: mine, theirs: theirs);
            },
            onLoaded: (people) {
              _people = people;
              _loadVibes();
            },
          ),
        ),
      ],
    ),
  );
}
