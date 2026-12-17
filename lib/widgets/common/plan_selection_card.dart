import 'package:flutter/material.dart';
import 'package:buddy/config/theme.dart';

/// Common plan duration helper used during payment & listing submission.
Duration getPlanDuration(String plan) {
  switch (plan) {
    case '1Day':
    case '1_day':
      return const Duration(days: 1);
    case '7Day':
    case '7Days':
    case '7_days':
      return const Duration(days: 7);
    case '15Day':
    case '15Days':
    case '15_days':
      return const Duration(days: 15);
    case '1Month':
    case '30Day':
    case '30Days':
    case '30_days':
    case '1MonthService':
      return const Duration(days: 30);
    case '3MonthService':
      return const Duration(days: 90);
    case '6MonthService':
      return const Duration(days: 180);
    default:
      return const Duration(days: 1);
  }
}

/// Unified plan selection card for listing forms.
class PlanSelectionCard extends StatelessWidget {
  final String planName;
  final double actualPrice;
  final double discountedPrice;
  final bool isSelected;
  final VoidCallback onSelect;

  const PlanSelectionCard({
    super.key,
    required this.planName,
    required this.actualPrice,
    this.discountedPrice = 0,
    required this.isSelected,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cardColor =
        theme.brightness == Brightness.dark
            ? const Color(0xFF23262F)
            : const Color.fromARGB(255, 226, 227, 231);
    final textPrimary = theme.textTheme.bodyLarge?.color ?? Colors.black;
    final textSecondary =
        theme.textTheme.bodyMedium?.color?.withOpacity(0.7) ?? Colors.black54;

    String duration = planName;
    bool hasDiscount = discountedPrice > 0 && discountedPrice < actualPrice;
    String formattedActual = '₹${actualPrice.toStringAsFixed(0)}';
    String formattedDiscounted =
        hasDiscount ? '₹${discountedPrice.toStringAsFixed(0)}' : '';

    return TweenAnimationBuilder(
      duration: const Duration(milliseconds: 600),
      tween: Tween<double>(begin: 0.0, end: 1.0),
      builder:
          (
            BuildContext context,
            double value,
            Widget? child,
          ) => Transform.scale(
            scale: 0.8 + (0.2 * value),
            child: Opacity(
              opacity: value,
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: onSelect,
                  borderRadius: BorderRadius.circular(
                    BuddyTheme.borderRadiusMd,
                  ),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    padding: const EdgeInsets.all(BuddyTheme.spacingMd),
                    decoration: BoxDecoration(
                      color:
                          isSelected
                              ? BuddyTheme.primaryColor.withOpacity(0.1)
                              : cardColor,
                      borderRadius: BorderRadius.circular(
                        BuddyTheme.borderRadiusMd,
                      ),
                      border: Border.all(
                        color:
                            isSelected
                                ? BuddyTheme.primaryColor
                                : Colors.grey.withOpacity(0.3),
                        width: isSelected ? 2 : 1,
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.access_time,
                          color:
                              isSelected
                                  ? BuddyTheme.primaryColor
                                  : Colors.grey,
                        ),
                        const SizedBox(width: BuddyTheme.spacingMd),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                duration,
                                style: TextStyle(
                                  color:
                                      isSelected
                                          ? BuddyTheme.primaryColor
                                          : textPrimary,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: BuddyTheme.spacingXs),
                              Text(
                                'Keep your listing active for ${duration.toLowerCase()}',
                                style: TextStyle(
                                  color: textSecondary,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (hasDiscount) ...[
                          Text(
                            formattedDiscounted,
                            style: TextStyle(
                              color:
                                  isSelected
                                      ? BuddyTheme.primaryColor
                                      : Colors.green,
                              fontWeight: FontWeight.bold,
                              fontSize: 18,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            formattedActual,
                            style: const TextStyle(
                              color: Colors.red,
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                              decoration: TextDecoration.lineThrough,
                            ),
                          ),
                        ] else ...[
                          Text(
                            formattedActual,
                            style: TextStyle(
                              color:
                                  isSelected
                                      ? BuddyTheme.primaryColor
                                      : textPrimary,
                              fontWeight: FontWeight.bold,
                              fontSize: 18,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
    );
  }
}

/// Unified plan benefits information card for listing forms.
class PlanInfoCard extends StatelessWidget {
  const PlanInfoCard({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(BuddyTheme.spacingMd),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            BuddyTheme.primaryColor.withOpacity(0.1),
            BuddyTheme.primaryColor.withOpacity(0.05),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(BuddyTheme.borderRadiusMd),
        border: Border.all(color: BuddyTheme.primaryColor.withOpacity(0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.info_outline, color: BuddyTheme.primaryColor),
              const SizedBox(width: BuddyTheme.spacingSm),
              Text(
                'Plan Benefits',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  color: BuddyTheme.primaryColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: BuddyTheme.spacingSm),
          Text(
            '• Your listing will be active for the selected duration\n'
            '• Featured placement in search results\n'
            '• Email notifications for interested flatmates\n'
            '• Option to extend duration later',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: BuddyTheme.textSecondaryColor,
            ),
          ),
        ],
      ),
    );
  }
}
