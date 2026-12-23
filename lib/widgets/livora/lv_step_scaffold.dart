import 'package:flutter/material.dart';
import 'package:buddy/config/livora_tokens.dart';

/// One step of a flow: back button, progress, title, scrolling body and a
/// button area pinned to the bottom.
class LvStepScaffold extends StatelessWidget {
  final String title;
  final String? subtitle;
  final double? progress;
  final VoidCallback? onBack;
  final List<Widget> children;
  final List<Widget> actions;

  const LvStepScaffold({
    super.key,
    required this.title,
    this.subtitle,
    this.progress,
    this.onBack,
    required this.children,
    this.actions = const [],
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Scaffold(
      backgroundColor: t.bg,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  height: 56,
                  child: Row(
                    children: [
                      if (onBack != null)
                        IconButton(
                          tooltip: 'Back',
                          icon: Icon(Icons.arrow_back, color: t.textPrimary),
                          onPressed: onBack,
                        ),
                      const Spacer(),
                    ],
                  ),
                ),
                if (progress != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: LivoraTokens.space24,
                    ),
                    child: LinearProgressIndicator(
                      value: progress,
                      color: t.primaryText,
                      backgroundColor: t.border,
                      semanticsLabel: 'Progress',
                    ),
                  ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.all(LivoraTokens.space24),
                    children: [
                      Text(title, style: t.display),
                      if (subtitle != null) ...[
                        const SizedBox(height: LivoraTokens.space8),
                        Text(
                          subtitle!,
                          style: t.body.copyWith(color: t.textSecondary),
                        ),
                      ],
                      const SizedBox(height: LivoraTokens.space24),
                      ...children,
                    ],
                  ),
                ),
                if (actions.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      LivoraTokens.space24,
                      LivoraTokens.space8,
                      LivoraTokens.space24,
                      LivoraTokens.space16,
                    ),
                    child: Column(children: actions),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
