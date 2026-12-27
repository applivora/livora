import 'package:flutter/material.dart';
import 'package:buddy/config/livora_tokens.dart';

/// Heading with an optional action, then its content.
class LvSection extends StatelessWidget {
  final String title;
  final String? action;
  final VoidCallback? onAction;
  final Widget child;

  const LvSection({
    super.key,
    required this.title,
    this.action,
    this.onAction,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Padding(
      padding: const EdgeInsets.only(top: LivoraTokens.space24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(title, style: t.section),
                ),
              ),
              if (action != null)
                TextButton(
                  onPressed: onAction,
                  style: TextButton.styleFrom(
                    foregroundColor: t.primaryText,
                    // Lines up with the right edge of the cards
                    padding: const EdgeInsets.only(left: LivoraTokens.space12),
                    minimumSize: const Size(0, LivoraTokens.minTouch),
                  ),
                  child: Text(action!),
                )
              else
                const SizedBox(height: LivoraTokens.minTouch),
            ],
          ),
          const SizedBox(height: LivoraTokens.space4),
          child,
        ],
      ),
    );
  }
}

/// Bordered card used for tiles and prompts.
class LvCard extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;

  const LvCard({super.key, required this.child, this.onTap});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Material(
      color: t.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(LivoraTokens.radiusCard),
      ),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(LivoraTokens.space16),
          child: child,
        ),
      ),
    );
  }
}

/// Icon in a soft coloured square.
class LvIconBox extends StatelessWidget {
  final IconData icon;
  final Color color;
  final double size;

  const LvIconBox(this.icon, {super.key, required this.color, this.size = 44});

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(size * 0.3),
    ),
    child: Icon(icon, color: color, size: size * 0.5),
  );
}

/// Round button used in page headers. Same size as the avatar beside it.
class LvRoundButton extends StatelessWidget {
  static const double size = 44;

  final IconData icon;
  final String label;
  final VoidCallback onPressed;

  /// Shown in a small dot, such as filters in use.
  final int count;

  const LvRoundButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
    this.count = 0,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return IconButton(
      icon: Badge(
        isLabelVisible: count > 0,
        label: Text('$count'),
        backgroundColor: t.primaryFill,
        textColor: t.onPrimary,
        child: Icon(icon, size: 22),
      ),
      tooltip: label,
      onPressed: onPressed,
      style: IconButton.styleFrom(
        fixedSize: const Size.square(size),
        minimumSize: const Size.square(size),
        padding: EdgeInsets.zero,
        backgroundColor: t.surface,
        foregroundColor: t.textPrimary,
        shape: const CircleBorder(),
      ),
    );
  }
}

/// Icon, title and a line of text, leading somewhere.
class LvTile extends StatelessWidget {
  final IconData icon;
  final Color? color;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;

  const LvTile({
    super.key,
    required this.icon,
    this.color,
    required this.title,
    this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return MergeSemantics(
      child: Semantics(
        button: true,
        child: LvCard(
          onTap: onTap,
          child: Row(
            children: [
              LvIconBox(icon, color: color ?? t.primaryText),
              const SizedBox(width: LivoraTokens.space12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: t.heading),
                    if (subtitle != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(subtitle!, style: t.label),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: LivoraTokens.space8),
              Icon(Icons.chevron_right, color: t.textSecondary),
            ],
          ),
        ),
      ),
    );
  }
}

/// Two to four choices in one pill, with a thumb that slides to the chosen one.
class LvSegments extends StatelessWidget {
  final Map<String, String> options;
  final String selected;
  final ValueChanged<String> onChanged;

  const LvSegments({
    super.key,
    required this.options,
    required this.selected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final keys = options.keys.toList();
    final dark = Theme.of(context).brightness == Brightness.dark;
    final at =
        keys.length < 2 ? 0.0 : keys.indexOf(selected) / (keys.length - 1);
    return Container(
      height: LivoraTokens.minTouch,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: t.border.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(LivoraTokens.radiusPill),
      ),
      child: Stack(
        children: [
          AnimatedAlign(
            duration: context.motion(LivoraTokens.pageMotion),
            curve: Curves.easeOutCubic,
            alignment: Alignment(at * 2 - 1, 0),
            child: FractionallySizedBox(
              widthFactor: 1 / keys.length,
              heightFactor: 1,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color:
                      dark
                          ? Color.lerp(t.border, t.textSecondary, 0.35)
                          : t.surface,
                  borderRadius: BorderRadius.circular(LivoraTokens.radiusPill),
                ),
              ),
            ),
          ),
          Row(
            children: [
              for (final key in keys)
                Expanded(
                  child: Semantics(
                    button: true,
                    selected: key == selected,
                    inMutuallyExclusiveGroup: true,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => onChanged(key),
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: LivoraTokens.space8,
                          ),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              options[key]!,
                              style: t.label.copyWith(
                                fontSize: 14,
                                color: t.textPrimary,
                                fontWeight:
                                    key == selected
                                        ? FontWeight.w600
                                        : FontWeight.w500,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Icon above a short label, in equal columns. Labels share one baseline.
class LvIconRow extends StatelessWidget {
  final List<({IconData icon, String label, Color color, VoidCallback onTap})>
  items;

  const LvIconRow(this.items, {super.key});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final large = MediaQuery.textScalerOf(context).scale(1) > 1.4;
    Widget item(
      ({IconData icon, String label, Color color, VoidCallback onTap}) i,
    ) => Semantics(
      button: true,
      child: InkWell(
        onTap: i.onTap,
        borderRadius: BorderRadius.circular(LivoraTokens.radiusCard),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: LivoraTokens.space8),
          child: Column(
            children: [
              LvIconBox(i.icon, color: i.color, size: 56),
              const SizedBox(height: LivoraTokens.space8),
              Text(
                i.label,
                style: t.label.copyWith(color: t.textPrimary),
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
    final perRow = large ? 2 : items.length;
    return Column(
      children: [
        for (var i = 0; i < items.length; i += perRow)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var c = i; c < i + perRow; c++)
                Expanded(
                  child: c < items.length ? item(items[c]) : const SizedBox(),
                ),
            ],
          ),
      ],
    );
  }
}

/// Sideways row of cards that line up.
class LvRail extends StatelessWidget {
  final List<Widget> children;

  const LvRail({super.key, required this.children});

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    clipBehavior: Clip.none,
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (i, child) in children.indexed) ...[
          if (i > 0) const SizedBox(width: LivoraTokens.space12),
          child,
        ],
      ],
    ),
  );
}

/// Tiles in equal-width columns that grow with their text.
class LvTileGrid extends StatelessWidget {
  final List<Widget> children;
  final int columns;

  const LvTileGrid({super.key, required this.children, this.columns = 2});

  @override
  Widget build(BuildContext context) {
    // Large text needs the full width
    final scale = MediaQuery.textScalerOf(context).scale(1);
    final count = scale > 1.4 ? 1 : columns;
    return Column(
      children: [
        for (var i = 0; i < children.length; i += count)
          Padding(
            padding: EdgeInsets.only(top: i == 0 ? 0 : LivoraTokens.space12),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var c = 0; c < count; c++) ...[
                    if (c > 0) const SizedBox(width: LivoraTokens.space12),
                    Expanded(
                      child:
                          i + c < children.length
                              ? children[i + c]
                              : const SizedBox.shrink(),
                    ),
                  ],
                ],
              ),
            ),
          ),
      ],
    );
  }
}
