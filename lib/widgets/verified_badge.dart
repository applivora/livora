import 'package:flutter/material.dart';

/// Verified Badge Widget - Shows trust signals for verified users
/// Displays verification status with icons and tooltips
class VerifiedBadge extends StatelessWidget {
  final bool isPhoneVerified;
  final bool isEmailVerified;
  final bool isIdVerified;
  final double size;

  const VerifiedBadge({
    Key? key,
    this.isPhoneVerified = false,
    this.isEmailVerified = false,
    this.isIdVerified = false,
    this.size = 20,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final List<Widget> badges = [];

    if (isPhoneVerified) {
      badges.add(
        _buildBadge(
          icon: Icons.phone_android,
          color: Colors.green,
          tooltip: 'Phone Verified',
          context: context,
        ),
      );
    }

    if (isEmailVerified) {
      badges.add(
        _buildBadge(
          icon: Icons.email,
          color: Colors.blue,
          tooltip: 'Email Verified',
          context: context,
        ),
      );
    }

    if (isIdVerified) {
      badges.add(
        _buildBadge(
          icon: Icons.verified_user,
          color: Colors.purple,
          tooltip: 'ID Verified',
          context: context,
        ),
      );
    }

    if (badges.isEmpty) {
      return const SizedBox.shrink();
    }

    return Row(mainAxisSize: MainAxisSize.min, children: badges);
  }

  Widget _buildBadge({
    required IconData icon,
    required Color color,
    required String tooltip,
    required BuildContext context,
  }) {
    return Padding(
      padding: const EdgeInsets.only(left: 4.0),
      child: Tooltip(
        message: tooltip,
        child: Container(
          padding: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            color: color.withOpacity(0.1),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, size: size, color: color),
        ),
      ),
    );
  }
}

/// Simplified Verified Badge for list items
class SimpleVerifiedBadge extends StatelessWidget {
  final bool isVerified;
  final double size;

  const SimpleVerifiedBadge({
    Key? key,
    required this.isVerified,
    this.size = 16,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    if (!isVerified) {
      return const SizedBox.shrink();
    }

    return Tooltip(
      message: 'Verified User',
      child: Icon(Icons.verified, size: size, color: Colors.blue),
    );
  }
}
