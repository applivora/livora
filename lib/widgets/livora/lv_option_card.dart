import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:buddy/config/livora_tokens.dart';

/// A large tappable choice. Selection shows as a border and a tick, so it
/// does not rely on colour alone.
class LvOptionCard extends StatelessWidget {
  final String emoji;
  final String label;
  final String? helper;
  final bool selected;
  final VoidCallback onTap;

  const LvOptionCard({
    super.key,
    required this.emoji,
    required this.label,
    this.helper,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final radius = BorderRadius.circular(LivoraTokens.radiusCard);
    return Semantics(
      button: true,
      selected: selected,
      child: Padding(
        padding: const EdgeInsets.only(bottom: LivoraTokens.space12),
        child: Material(
          color: t.surface,
          borderRadius: radius,
          child: InkWell(
            borderRadius: radius,
            onTap: () {
              HapticFeedback.selectionClick();
              onTap();
            },
            child: AnimatedContainer(
              duration: context.motion(LivoraTokens.tapMotion),
              constraints: const BoxConstraints(
                minHeight: LivoraTokens.minTouch,
              ),
              padding: const EdgeInsets.all(LivoraTokens.space16),
              decoration: BoxDecoration(
                borderRadius: radius,
                border: Border.all(
                  color: selected ? t.primaryText : t.border,
                  width: selected ? 2 : 1,
                ),
              ),
              child: Row(
                children: [
                  ExcludeSemantics(
                    child: Text(emoji, style: const TextStyle(fontSize: 24)),
                  ),
                  const SizedBox(width: LivoraTokens.space12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(label, style: t.heading),
                        if (helper != null) Text(helper!, style: t.label),
                      ],
                    ),
                  ),
                  if (selected) Icon(Icons.check_circle, color: t.primaryText),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
