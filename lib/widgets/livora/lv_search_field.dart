import 'package:flutter/material.dart';
import 'package:buddy/config/livora_tokens.dart';

class LvSearchField extends StatelessWidget {
  final TextEditingController? controller;
  final FocusNode? focusNode;
  final String hint;

  /// Makes the field a button that opens search elsewhere.
  final VoidCallback? onTap;

  /// Opens the map search from inside the field.
  final VoidCallback? onMap;

  const LvSearchField({
    super.key,
    this.controller,
    this.focusNode,
    required this.hint,
    this.onTap,
    this.onMap,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final map =
        onMap == null
            ? null
            : IconButton(
              icon: const Icon(Icons.map_outlined),
              tooltip: 'Search on the map',
              color: t.primaryText,
              onPressed: onMap,
            );
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(LivoraTokens.radiusPill),
      borderSide: BorderSide(color: t.border),
    );
    if (onTap != null) {
      return Semantics(
        button: true,
        child: Material(
          color: t.surface,
          shape: StadiumBorder(side: BorderSide(color: t.border)),
          child: InkWell(
            onTap: onTap,
            customBorder: const StadiumBorder(),
            child: Padding(
              padding: const EdgeInsets.only(
                left: LivoraTokens.space16,
                right: LivoraTokens.space4,
              ),
              child: Row(
                children: [
                  Icon(Icons.search, color: t.textSecondary),
                  const SizedBox(width: LivoraTokens.space12),
                  Expanded(
                    child: Text(
                      hint,
                      style: t.body.copyWith(color: t.textSecondary),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  map ?? const SizedBox(height: LivoraTokens.minTouch),
                ],
              ),
            ),
          ),
        ),
      );
    }
    return ValueListenableBuilder(
      valueListenable: controller!,
      builder:
          (context, value, _) => TextField(
            controller: controller,
            focusNode: focusNode,
            style: t.body,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: t.body.copyWith(color: t.textSecondary),
              prefixIcon: Icon(Icons.search, color: t.textSecondary),
              suffixIcon:
                  value.text.isEmpty
                      ? map
                      : IconButton(
                        icon: const Icon(Icons.close),
                        tooltip: 'Clear search',
                        color: t.textSecondary,
                        onPressed: controller!.clear,
                      ),
              filled: true,
              fillColor: t.surface,
              contentPadding: const EdgeInsets.symmetric(
                vertical: LivoraTokens.space12,
              ),
              border: border,
              enabledBorder: border,
              focusedBorder: border.copyWith(
                borderSide: BorderSide(color: t.primaryText, width: 2),
              ),
            ),
          ),
    );
  }
}
