import 'package:flutter/material.dart';
import 'package:buddy/config/livora_tokens.dart';
import 'package:buddy/widgets/livora/lv_section.dart';

class LvEmptyState extends StatelessWidget {
  final String emoji;

  /// Used instead of [emoji] when given.
  final IconData? icon;
  final String title;
  final String message;
  final Widget? action;

  const LvEmptyState({
    super.key,
    this.emoji = '',
    this.icon,
    required this.title,
    required this.message,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(LivoraTokens.space32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null)
              LvIconBox(icon!, color: t.primaryText, size: 72)
            else
              ExcludeSemantics(
                child: Text(emoji, style: const TextStyle(fontSize: 48)),
              ),
            const SizedBox(height: LivoraTokens.space12),
            Text(title, style: t.heading, textAlign: TextAlign.center),
            const SizedBox(height: LivoraTokens.space8),
            Text(
              message,
              style: t.body.copyWith(color: t.textSecondary),
              textAlign: TextAlign.center,
            ),
            if (action != null) ...[
              const SizedBox(height: LivoraTokens.space16),
              action!,
            ],
          ],
        ),
      ),
    );
  }
}
