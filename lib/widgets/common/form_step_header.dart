import 'package:flutter/material.dart';
import 'package:buddy/config/theme.dart';

/// Animated step header for multi-step listing forms.
class FormStepHeader extends StatelessWidget {
  final String title;
  final String subtitle;

  const FormStepHeader({
    super.key,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder(
      duration: const Duration(milliseconds: 800),
      tween: Tween<double>(begin: 0.0, end: 1.0),
      builder:
          (BuildContext context, double value, Widget? child) =>
              Transform.scale(
                scale: 0.8 + (0.2 * value),
                child: Opacity(
                  opacity: value,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: Theme.of(context).textTheme.headlineSmall
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: BuddyTheme.spacingXs),
                      Text(
                        subtitle,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: BuddyTheme.textSecondaryColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
    );
  }
}
