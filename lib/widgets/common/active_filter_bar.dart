import 'package:flutter/material.dart';
import 'package:buddy/config/livora_tokens.dart';
import 'package:buddy/models/filter_criteria.dart';
import 'package:buddy/models/saved_search.dart';
import 'package:buddy/services/saved_search_service.dart';
import 'package:buddy/widgets/livora/lv_money_field.dart';

/// Filters in use and saved searches. Takes no space when there are none.
class ActiveFilterBar extends StatefulWidget {
  final FilterCriteria criteria;
  final String category;
  final ValueChanged<FilterCriteria> onCriteriaChanged;

  const ActiveFilterBar({
    super.key,
    required this.criteria,
    required this.category,
    required this.onCriteriaChanged,
  });

  @override
  State<ActiveFilterBar> createState() => _ActiveFilterBarState();
}

class _ActiveFilterBarState extends State<ActiveFilterBar> {
  late final Stream<List<SavedSearch>> _searches = SavedSearchService()
      .getSavedSearchesStream(category: widget.category);

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final c = widget.criteria;
    void set(FilterCriteria next) => widget.onCriteriaChanged(next);
    final active = <(String, FilterCriteria)>[
      if (c.locality != null) (c.location, c.copyWith(location: 'All Cities')),
      if (c.minBudget > 0 || c.maxBudget < FilterCriteria.budgetLimit)
        (
          '₹${formatIndian(c.minBudget.round())} to '
              '₹${formatIndian(c.maxBudget.round())}'
              '${c.maxBudget < FilterCriteria.budgetLimit ? '' : '+'}',
          c.copyWith(minBudget: 0, maxBudget: FilterCriteria.budgetLimit),
        ),
      if (c.genderPreference != 'All')
        (c.genderPreference, c.copyWith(genderPreference: 'All')),
      if (c.roomType != 'All' && widget.category != 'service')
        (c.roomTypeLabel, c.copyWith(roomType: 'All')),
      if (c.flatSize != 'All') (c.flatSize, c.copyWith(flatSize: 'All')),
      if (c.moveInDate != null)
        (
          'By ${c.moveInDate!.day}/${c.moveInDate!.month}',
          c.copyWith(clearMoveIn: true),
        ),
      for (final a in c.amenities)
        (a, c.copyWith(amenities: [...c.amenities]..remove(a))),
      for (final tag in c.lifestyleTags)
        (tag, c.copyWith(lifestyleTags: [...c.lifestyleTags]..remove(tag))),
    ];
    return StreamBuilder<List<SavedSearch>>(
      stream: _searches,
      builder:
          (context, snapshot) =>
              active.isEmpty && (snapshot.data ?? const []).isEmpty
                  ? const SizedBox.shrink()
                  : SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    clipBehavior: Clip.none,
                    padding: const EdgeInsets.only(top: LivoraTokens.space8),
                    child: Row(
                      children: [
                        for (final (label, without) in active)
                          Padding(
                            padding: const EdgeInsets.only(
                              right: LivoraTokens.space8,
                            ),
                            child: InputChip(
                              label: Text(label),
                              labelStyle: t.body,
                              backgroundColor: t.surface,
                              side: BorderSide(color: t.primaryText),
                              deleteIconColor: t.textSecondary,
                              deleteButtonTooltipMessage: 'Remove $label',
                              onDeleted: () => set(without),
                            ),
                          ),
                        for (final s in snapshot.data ?? const <SavedSearch>[])
                          Padding(
                            padding: const EdgeInsets.only(
                              right: LivoraTokens.space8,
                            ),
                            child: InputChip(
                              avatar: Icon(
                                Icons.bookmark,
                                size: 18,
                                color: t.vibe,
                              ),
                              label: Text(s.title),
                              labelStyle: t.body,
                              backgroundColor: t.surface,
                              side: BorderSide(color: t.border),
                              deleteIconColor: t.textSecondary,
                              deleteButtonTooltipMessage:
                                  'Delete saved search ${s.title}',
                              onPressed: () => set(s.criteria),
                              onDeleted:
                                  () => SavedSearchService().deleteSavedSearch(
                                    s.id,
                                  ),
                            ),
                          ),
                      ],
                    ),
                  ),
    );
  }
}
