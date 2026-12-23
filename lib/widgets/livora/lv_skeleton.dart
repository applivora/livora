import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';
import 'package:buddy/config/livora_tokens.dart';

/// Placeholder block shown while content loads.
class LvSkeleton extends StatelessWidget {
  final double height;
  final double width;

  const LvSkeleton({super.key, this.height = 16, this.width = double.infinity});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final box = Container(
      height: height,
      width: width,
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(LivoraTokens.radiusInput),
      ),
    );
    if (MediaQuery.of(context).disableAnimations) return box;
    return Shimmer.fromColors(
      baseColor: t.surface,
      highlightColor: t.border,
      child: box,
    );
  }
}
