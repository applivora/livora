import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:buddy/config/livora_tokens.dart';
import 'package:buddy/services/saved_listings.dart';
import 'package:buddy/widgets/listing/listing_card.dart';
import 'package:buddy/widgets/livora/lv_empty_state.dart';

typedef _Saved = ({String category, Map<String, dynamic> data});

/// Rooms, PGs and services this person saved.
class WishlistPage extends StatefulWidget {
  const WishlistPage({super.key});

  @override
  State<WishlistPage> createState() => _WishlistPageState();
}

class _WishlistPageState extends State<WishlistPage> {
  /// Null for a listing that is gone or hidden.
  final _loaded = <String, _Saved?>{};
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    SavedListings.start();
    SavedListings.ids.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    SavedListings.ids.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final missing = [
      for (final id in SavedListings.ids.value ?? const <String>[])
        if (!_loaded.containsKey(id)) id,
    ];
    if (mounted) setState(() => _failed = false);
    await Future.wait(missing.map(_get));
    if (mounted) setState(() {});
  }

  Future<void> _get(String id) async {
    try {
      final doc =
          await FirebaseFirestore.instance.collection('listings').doc(id).get();
      final data = doc.data();
      final category = data?['type'];
      _loaded[id] =
          data == null ||
                  !const {'room', 'hostel', 'service'}.contains(category)
              ? null
              : (category: '$category', data: {...data, 'id': id});
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') {
        _loaded[id] = null; // Hidden by its owner
      } else {
        debugPrint('Could not load saved listing: $e');
        _failed = true;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final ids = SavedListings.ids.value;
    final found = [
      for (final id in ids ?? const <String>[])
        if (_loaded[id] case final item?) item,
    ];
    final waiting =
        ids == null || (!_failed && ids.any((id) => !_loaded.containsKey(id)));
    final gone = ids?.where((id) => _loaded.containsKey(id)).length ?? 0;
    return Scaffold(
      backgroundColor: t.bg,
      appBar: AppBar(title: const Text('Wishlist')),
      body:
          found.isEmpty && waiting
              ? const Center(child: CircularProgressIndicator())
              : found.isEmpty
              ? LvEmptyState(
                icon: _failed ? Icons.wifi_off_outlined : Icons.bookmark_border,
                title:
                    _failed ? "Couldn't load your wishlist" : 'Nothing saved',
                message:
                    _failed
                        ? 'Check your connection and open this again.'
                        : gone > 0
                        ? 'The places you saved are no longer listed.'
                        : 'Tap the bookmark on any place to keep it here.',
              )
              : Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: ListView.separated(
                    padding: const EdgeInsets.all(LivoraTokens.space16),
                    itemCount: found.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 20),
                    itemBuilder:
                        (_, i) => ListingCard(
                          key: ValueKey(found[i].data['id']),
                          category: found[i].category,
                          data: found[i].data,
                        ),
                  ),
                ),
              ),
    );
  }
}
