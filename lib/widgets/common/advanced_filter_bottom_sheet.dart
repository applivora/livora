import 'package:flutter/material.dart';
import 'package:buddy/config/launch_cities.dart';
import 'package:buddy/config/livora_tokens.dart';
import 'package:buddy/models/amenities.dart';
import 'package:buddy/models/filter_criteria.dart';
import 'package:buddy/models/saved_search.dart';
import 'package:buddy/models/sharing_types.dart';
import 'package:buddy/services/saved_search_service.dart';
import 'package:buddy/widgets/livora/lv_button.dart';
import 'package:buddy/widgets/livora/lv_chip_group.dart';
import 'package:buddy/widgets/livora/lv_money_field.dart';
import 'package:buddy/widgets/notification_prompt.dart';

/// The tags a Vibe Check can produce (see `vibeFilterTags`).
const _lifestyleTags = [
  'Early Bird',
  'Night Owl',
  'Non-Smoker',
  'Vegetarian',
  'Clean & Tidy',
  'Party Friendly',
];

/// Filters for one category: only those that category can answer.
class AdvancedFilterBottomSheet extends StatefulWidget {
  final FilterCriteria initialCriteria;
  final String category; // 'room', 'flatmate', 'hostel', 'service'
  final ValueChanged<FilterCriteria> onApply;

  const AdvancedFilterBottomSheet({
    super.key,
    required this.initialCriteria,
    required this.category,
    required this.onApply,
  });

  static Future<void> show({
    required BuildContext context,
    required FilterCriteria initialCriteria,
    required String category,
    required ValueChanged<FilterCriteria> onApply,
  }) => showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: context.tokens.bg,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(LivoraTokens.radiusSheet),
      ),
    ),
    builder:
        (_) => AdvancedFilterBottomSheet(
          initialCriteria: initialCriteria,
          category: category,
          onApply: onApply,
        ),
  );

  @override
  State<AdvancedFilterBottomSheet> createState() =>
      _AdvancedFilterBottomSheetState();
}

class _AdvancedFilterBottomSheetState extends State<AdvancedFilterBottomSheet> {
  late FilterCriteria _c = widget.initialCriteria;
  String? _note;

  void _set(FilterCriteria next) => setState(() => _c = next);

  Future<void> _saveSearch() async {
    final name = await showDialog<String>(
      context: context,
      builder:
          (_) => _NameDialog(
            initial: _c.locality ?? 'My ${widget.category} search',
          ),
    );
    if (name == null || !mounted) return;
    final saved = await SavedSearchService().saveSearch(
      SavedSearch(
        id: '',
        userId: '',
        title: name.isEmpty ? 'My search' : name,
        category: widget.category,
        criteria: _c,
        createdAt: DateTime.now(),
      ),
    );
    if (!mounted) return;
    // A snack bar would be hidden behind this sheet
    setState(
      () => _note = saved ? 'Search saved' : 'Could not save. Try again.',
    );
    if (saved) await maybeAskForNotifications(context);
  }

  Widget _group(String title, Widget child) => Padding(
    padding: const EdgeInsets.only(bottom: LivoraTokens.space24),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(title, style: context.tokens.heading),
        ),
        const SizedBox(height: LivoraTokens.space8),
        child,
      ],
    ),
  );

  Widget _choice(
    String title,
    Map<String, String> options,
    String value,
    FilterCriteria Function(String value) change,
  ) => _group(
    title,
    LvChipGroup<String>(
      options: options,
      selected: value == 'All' ? null : value,
      onChanged: (v) => _set(change(v ?? 'All')),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final category = widget.category;
    const limit = FilterCriteria.budgetLimit;
    final area = _c.locality;
    final isRoom = category == 'room';
    final isHome = isRoom || category == 'hostel';
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            LivoraTokens.space16,
            LivoraTokens.space12,
            LivoraTokens.space4,
            0,
          ),
          child: Row(
            children: [
              Expanded(child: Text('Filters', style: t.title)),
              TextButton(
                onPressed: () => _set(FilterCriteria.empty),
                child: const Text('Reset'),
              ),
              IconButton(
                icon: const Icon(Icons.close),
                tooltip: 'Close',
                color: t.textPrimary,
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
        ),
        Flexible(
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.all(LivoraTokens.space16),
            children: [
              if (category != 'service')
                _group(
                  'Budget per month',
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '₹${formatIndian(_c.minBudget.round())} to '
                        '₹${formatIndian(_c.maxBudget.round())}'
                        '${_c.maxBudget >= limit ? ' or more' : ''}',
                        style: t.body,
                      ),
                      RangeSlider(
                        values: RangeValues(
                          _c.minBudget.clamp(0, limit),
                          _c.maxBudget.clamp(0, limit),
                        ),
                        max: limit,
                        divisions: 50,
                        activeColor: t.primaryFill,
                        inactiveColor: t.border,
                        labels: RangeLabels(
                          '₹${formatIndian(_c.minBudget.round())}',
                          '₹${formatIndian(_c.maxBudget.round())}',
                        ),
                        onChanged:
                            (v) => _set(
                              _c.copyWith(minBudget: v.start, maxBudget: v.end),
                            ),
                      ),
                    ],
                  ),
                ),
              _group(
                'City',
                LvChipGroup<String>(
                  options: {
                    for (final city in launchCities) city.name: city.name,
                    if (area != null &&
                        !launchCities.any((city) => city.name == area))
                      area: area,
                  },
                  selected: area,
                  onChanged:
                      (v) => _set(_c.copyWith(location: v ?? 'All Cities')),
                ),
              ),
              if (category != 'service')
                _choice(
                  category == 'flatmate' ? 'They are' : 'Open to',
                  {
                    'Male': 'Men',
                    'Female': 'Women',
                    if (category != 'flatmate') 'Mixed': 'Anyone',
                  },
                  _c.genderPreference,
                  (v) => _c.copyWith(genderPreference: v),
                ),
              if (category != 'service')
                _choice(
                  'Room',
                  category == 'hostel'
                      ? {for (final s in sharingTypes) s.roomTypeKey: s.label}
                      : const {'Private': 'Private', 'Shared': 'Shared'},
                  _c.roomType,
                  (v) => _c.copyWith(roomType: v),
                ),
              if (isRoom)
                _choice(
                  'Flat size',
                  const {
                    '1RK': '1 RK',
                    '1BHK': '1 BHK',
                    '2BHK': '2 BHK',
                    '3BHK': '3 BHK',
                    '4+ BHK': '4+ BHK',
                  },
                  _c.flatSize,
                  (v) => _c.copyWith(flatSize: v),
                ),
              if (isRoom) _group('Available by', _moveIn()),
              if (isHome)
                _group(
                  'Has any of',
                  LvMultiChipGroup<String>(
                    options: {
                      for (final a in isRoom ? roomAmenities : pgAmenities)
                        a: a,
                    },
                    selected: _c.amenities.toSet(),
                    onChanged: (v) => _set(_c.copyWith(amenities: v.toList())),
                  ),
                ),
              if (category == 'flatmate')
                _group(
                  'Lifestyle, any of',
                  LvMultiChipGroup<String>(
                    options: {for (final tag in _lifestyleTags) tag: tag},
                    selected: _c.lifestyleTags.toSet(),
                    onChanged:
                        (v) => _set(_c.copyWith(lifestyleTags: v.toList())),
                  ),
                ),
            ],
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.all(LivoraTokens.space16),
            child: Column(
              children: [
                if (_note != null)
                  Semantics(
                    liveRegion: true,
                    child: Text(_note!, style: t.label),
                  ),
                LvButton(
                  label: 'Show results',
                  onPressed: () async {
                    widget.onApply(_c);
                    Navigator.pop(context);
                  },
                ),
                TextButton.icon(
                  onPressed: _saveSearch,
                  icon: const Icon(Icons.bookmark_add_outlined),
                  label: const Text('Save this search'),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _moveIn() {
    final t = context.tokens;
    final date = _c.moveInDate;
    return Row(
      children: [
        OutlinedButton.icon(
          icon: const Icon(Icons.calendar_month_outlined),
          label: Text(
            date == null
                ? 'Any date'
                : '${date.day}/${date.month}/${date.year}',
          ),
          style: OutlinedButton.styleFrom(
            foregroundColor: t.textPrimary,
            side: BorderSide(color: t.border),
            minimumSize: const Size(0, LivoraTokens.minTouch),
          ),
          onPressed: () async {
            final today = DateUtils.dateOnly(DateTime.now());
            final picked = await showDatePicker(
              context: context,
              initialDate: date == null || date.isBefore(today) ? today : date,
              firstDate: today,
              lastDate: today.add(const Duration(days: 365)),
            );
            if (picked != null) _set(_c.copyWith(moveInDate: picked));
          },
        ),
        if (date != null)
          IconButton(
            icon: const Icon(Icons.close),
            tooltip: 'Clear date',
            color: t.textSecondary,
            onPressed: () => _set(_c.copyWith(clearMoveIn: true)),
          ),
      ],
    );
  }
}

class _NameDialog extends StatefulWidget {
  final String initial;

  const _NameDialog({required this.initial});

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final _name = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Save this search'),
    content: TextField(
      controller: _name,
      autofocus: true,
      maxLength: 40,
      decoration: const InputDecoration(labelText: 'Name'),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      TextButton(
        onPressed: () => Navigator.pop(context, _name.text.trim()),
        child: const Text('Save'),
      ),
    ],
  );
}
