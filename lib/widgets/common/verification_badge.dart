import 'package:flutter/material.dart';
import 'package:buddy/config/theme.dart';
import 'package:buddy/services/verification_service.dart';

class VerificationBadge extends StatelessWidget {
  final String? userId;
  final bool isVerified;
  final double size;
  final bool showTooltip;
  final bool showLabel;
  final VoidCallback? onTap;

  const VerificationBadge({
    super.key,
    this.userId,
    this.isVerified = true,
    this.size = 16.0,
    this.showTooltip = true,
    this.showLabel = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    if (userId != null && userId!.isNotEmpty) {
      return StreamBuilder<VerificationStatus>(
        stream: VerificationService().getVerificationStatusStream(userId),
        builder: (context, snapshot) {
          final verified = snapshot.data?.isVerified ?? isVerified;
          return _buildBadgeContent(context, verified);
        },
      );
    }
    return _buildBadgeContent(context, isVerified);
  }

  Widget _buildBadgeContent(BuildContext context, bool verified) {
    if (!verified) {
      if (showLabel && onTap != null) {
        return InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: Colors.amber.withOpacity(0.15),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: Colors.amber.withOpacity(0.4),
                width: 1,
              ),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.shield_outlined, size: 13, color: Colors.amber),
                SizedBox(width: 4),
                Text(
                  'Get Verified',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: Colors.amber,
                  ),
                ),
              ],
            ),
          ),
        );
      }
      return const SizedBox.shrink();
    }

    Widget badge = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: EdgeInsets.all(size * 0.15),
          decoration: BoxDecoration(
            color: const Color(0xFF10B981).withOpacity(0.18),
            shape: BoxShape.circle,
          ),
          child: Icon(
            Icons.verified_rounded,
            size: size,
            color: const Color(0xFF10B981),
          ),
        ),
        if (showLabel) ...[
          const SizedBox(width: 4),
          const Text(
            'Verified',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: Color(0xFF10B981),
            ),
          ),
        ],
      ],
    );

    if (onTap != null) {
      badge = InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: badge,
      );
    }

    if (!showTooltip) return badge;

    return Tooltip(message: 'Verified User', child: badge);
  }
}
