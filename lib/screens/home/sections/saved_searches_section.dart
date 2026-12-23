import 'package:flutter/material.dart';
import 'package:buddy/config/category_style.dart';
import 'package:buddy/config/livora_tokens.dart';
import 'package:buddy/models/saved_search.dart';
import 'package:buddy/services/saved_search_service.dart';
import 'package:buddy/widgets/livora/lv_section.dart';

/// Saved searches, each opening its category with the filters applied.
class SavedSearchesSection extends StatefulWidget {
  final ValueChanged<SavedSearch> onOpen;

  const SavedSearchesSection({super.key, required this.onOpen});

  @override
  State<SavedSearchesSection> createState() => _SavedSearchesSectionState();
}

class _SavedSearchesSectionState extends State<SavedSearchesSection> {
  late final Stream<List<SavedSearch>> _searches =
      SavedSearchService().getSavedSearchesStream();

  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: _searches,
    builder: (context, snapshot) {
      final searches = snapshot.data ?? const <SavedSearch>[];
      if (searches.isEmpty) return const SizedBox.shrink();
      return LvSection(
        title: 'Saved searches',
        child: Wrap(
          spacing: LivoraTokens.space8,
          runSpacing: LivoraTokens.space8,
          children: [
            for (final s in searches)
              ActionChip(
                avatar: Icon(
                  CategoryStyle.of(s.category).icon,
                  color: CategoryStyle.of(s.category).accent(context),
                ),
                label: Text(s.title),
                labelStyle: context.tokens.body,
                backgroundColor: context.tokens.surface,
                shape: StadiumBorder(
                  side: BorderSide(color: context.tokens.border),
                ),
                onPressed: () => widget.onOpen(s),
              ),
          ],
        ),
      );
    },
  );
}
