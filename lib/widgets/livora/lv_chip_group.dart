import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:buddy/config/livora_tokens.dart';

/// Single-select chips. Tapping the selected chip clears it.
class LvChipGroup<T> extends StatelessWidget {
  final Map<T, String> options;
  final T? selected;
  final ValueChanged<T?> onChanged;

  const LvChipGroup({
    super.key,
    required this.options,
    required this.selected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) => _ChipWrap<T>(
    options: options,
    isSelected: (value) => value == selected,
    onChanged: (value, on) => onChanged(on ? value : null),
  );
}

/// Multi-select chips.
class LvMultiChipGroup<T> extends StatelessWidget {
  final Map<T, String> options;
  final Set<T> selected;
  final ValueChanged<Set<T>> onChanged;

  const LvMultiChipGroup({
    super.key,
    required this.options,
    required this.selected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) => _ChipWrap<T>(
    options: options,
    isSelected: selected.contains,
    onChanged:
        (value, on) =>
            onChanged(on ? {...selected, value} : selected.difference({value})),
  );
}

class _ChipWrap<T> extends StatelessWidget {
  final Map<T, String> options;
  final bool Function(T value) isSelected;
  final void Function(T value, bool on) onChanged;

  const _ChipWrap({
    required this.options,
    required this.isSelected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Wrap(
      spacing: LivoraTokens.space8,
      runSpacing: LivoraTokens.space4,
      children: [
        for (final entry in options.entries)
          ChoiceChip(
            label: Text(entry.value),
            selected: isSelected(entry.key),
            showCheckmark: true,
            checkmarkColor: t.primaryText,
            backgroundColor: t.surface,
            selectedColor: t.surface,
            labelStyle: t.body,
            materialTapTargetSize: MaterialTapTargetSize.padded,
            padding: const EdgeInsets.all(LivoraTokens.space8),
            shape: StadiumBorder(
              side: BorderSide(
                color: isSelected(entry.key) ? t.primaryText : t.border,
              ),
            ),
            onSelected: (on) {
              HapticFeedback.selectionClick();
              onChanged(entry.key, on);
            },
          ),
      ],
    );
  }
}
