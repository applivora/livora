import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:buddy/config/livora_tokens.dart';

enum LvButtonStyle { primary, secondary, text }

/// Full width button. While [onPressed] is running it shows a spinner and
/// ignores further taps.
class LvButton extends StatefulWidget {
  final String label;
  final Future<void> Function()? onPressed;
  final LvButtonStyle style;
  final IconData? icon;
  final bool loading;

  const LvButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.style = LvButtonStyle.primary,
    this.icon,
    this.loading = false,
  });

  @override
  State<LvButton> createState() => _LvButtonState();
}

class _LvButtonState extends State<LvButton> {
  bool _busy = false;

  Future<void> _press() async {
    if (_busy) return;
    setState(() => _busy = true);
    HapticFeedback.selectionClick();
    try {
      await widget.onPressed!();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final busy = _busy || widget.loading;
    final onTap = widget.onPressed == null || busy ? null : _press;
    final primary = widget.style == LvButtonStyle.primary;
    final foreground = primary ? t.onPrimary : t.primaryText;

    final child =
        busy
            ? SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: foreground,
              ),
            )
            : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (widget.icon != null) ...[
                  Icon(widget.icon, size: 20),
                  const SizedBox(width: LivoraTokens.space8),
                ],
                Flexible(
                  child: Text(widget.label, textAlign: TextAlign.center),
                ),
              ],
            );

    const shape = StadiumBorder();
    const minimum = Size(double.infinity, LivoraTokens.minTouch);
    const text = TextStyle(fontSize: 15, fontWeight: FontWeight.w600);
    const padding = EdgeInsets.symmetric(
      horizontal: LivoraTokens.space16,
      vertical: LivoraTokens.space12,
    );

    return switch (widget.style) {
      LvButtonStyle.primary => FilledButton(
        onPressed: onTap,
        style: FilledButton.styleFrom(
          backgroundColor: t.primaryFill,
          foregroundColor: t.onPrimary,
          minimumSize: minimum,
          padding: padding,
          shape: shape,
          textStyle: text,
        ),
        child: child,
      ),
      LvButtonStyle.secondary => OutlinedButton(
        onPressed: onTap,
        style: OutlinedButton.styleFrom(
          foregroundColor: t.primaryText,
          side: BorderSide(color: t.border),
          minimumSize: minimum,
          padding: padding,
          shape: shape,
          textStyle: text,
        ),
        child: child,
      ),
      LvButtonStyle.text => TextButton(
        onPressed: onTap,
        style: TextButton.styleFrom(
          foregroundColor: t.primaryText,
          minimumSize: minimum,
          padding: padding,
          shape: shape,
          textStyle: text,
        ),
        child: child,
      ),
    };
  }
}
