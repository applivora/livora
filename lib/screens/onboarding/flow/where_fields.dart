import 'package:flutter/material.dart';
import 'package:buddy/config/launch_cities.dart';
import 'package:buddy/config/livora_tokens.dart';
import 'package:buddy/models/move_in.dart';
import 'package:buddy/models/onboarding_draft.dart';
import 'package:buddy/widgets/livora/lv_chip_group.dart';
import 'package:buddy/widgets/livora/lv_money_field.dart';
import 'package:buddy/widgets/location_autocomplete_field.dart';

/// City, area, budget and move-in. Call [WhereFieldsState.apply] to copy what
/// was typed into [draft].
class WhereFields extends StatefulWidget {
  final OnboardingDraft draft;

  const WhereFields({super.key, required this.draft});

  @override
  State<WhereFields> createState() => WhereFieldsState();
}

class WhereFieldsState extends State<WhereFields> {
  static String _money(int? v) => v == null ? '' : formatIndian(v);

  OnboardingDraft get _draft => widget.draft;
  late final _area = TextEditingController(text: _draft.areaLabel);
  late final _min = TextEditingController(text: _money(_draft.budgetMin));
  late final _max = TextEditingController(text: _money(_draft.budgetMax));

  @override
  void dispose() {
    _area.dispose();
    _min.dispose();
    _max.dispose();
    super.dispose();
  }

  void apply() {
    var min = parseMoney(_min.text);
    var max = parseMoney(_max.text);
    if (min != null && max != null && min > max) (min, max) = (max, min);
    _draft.budgetMin = min;
    _draft.budgetMax = max;
    // Text typed without picking a suggestion still counts
    if (_area.text.trim() != _draft.areaLabel) {
      _draft.areaLabel = _area.text.trim();
      _draft.lat = null;
      _draft.lng = null;
      final found = cityIdFor(_draft.areaLabel, null, null);
      if (found != otherCityId) _draft.cityId = found;
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    const gap = SizedBox(height: LivoraTokens.space16);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LvChipGroup<String>(
          options: {
            for (final city in launchCities) city.id: city.name,
            otherCityId: 'Somewhere else',
          },
          selected: _draft.cityId,
          onChanged: (value) => setState(() => _draft.cityId = value),
        ),
        gap,
        LocationAutocompleteField(
          controller: _area,
          label: 'Area, college or office',
          hint: 'Start typing',
          icon: Icons.location_on_outlined,
          onLocationSelected: (result) {
            setState(() {
              _draft.areaLabel = _area.text.trim();
              _draft.lat = result.latitude;
              _draft.lng = result.longitude;
              _draft.cityId = cityIdFor(
                result.formattedAddress,
                result.latitude,
                result.longitude,
              );
            });
          },
        ),
        gap,
        Text('Monthly budget', style: t.heading),
        const SizedBox(height: LivoraTokens.space8),
        Row(
          children: [
            Expanded(child: LvMoneyField(controller: _min, label: 'From')),
            const SizedBox(width: LivoraTokens.space12),
            Expanded(child: LvMoneyField(controller: _max, label: 'Up to')),
          ],
        ),
        gap,
        Text('When are you moving?', style: t.heading),
        const SizedBox(height: LivoraTokens.space8),
        LvChipGroup<String>(
          options: moveInLabels,
          selected: _draft.moveIn,
          onChanged: (value) => setState(() => _draft.moveIn = value),
        ),
      ],
    );
  }
}
