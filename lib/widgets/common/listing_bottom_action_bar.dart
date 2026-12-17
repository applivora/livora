import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:buddy/config/theme.dart';
import 'package:buddy/services/user_repository.dart';
import 'package:buddy/widgets/premium_plan_prompt_sheet.dart';
import 'package:buddy/screens/chat/chat_screen.dart';

/// Reusable sticky bottom action bar for listing detail pages (Call & Message).
class ListingBottomActionBar extends StatelessWidget {
  final String? phone;
  final String? otherUserId;
  final String? otherUserName;

  const ListingBottomActionBar({
    super.key,
    this.phone,
    required this.otherUserId,
    this.otherUserName,
  });

  Future<void> _handleCall(BuildContext context) async {
    if (phone == null || phone!.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No phone number available.')),
      );
      return;
    }

    if (!await UserRepository.hasActivePlan()) {
      if (context.mounted) {
        showModalBottomSheet(
          context: context,
          backgroundColor: Colors.transparent,
          isScrollControlled: true,
          builder: (ctx) => const PremiumPlanPromptSheet(),
        );
      }
      return;
    }

    final Uri phoneUri = Uri(scheme: 'tel', path: phone!.trim());
    await launchUrl(phoneUri);
  }

  Future<void> _handleMessage(BuildContext context) async {
    if (!await UserRepository.hasActivePlan() &&
        !await UserRepository.hasActiveListing()) {
      if (context.mounted) {
        showModalBottomSheet(
          context: context,
          backgroundColor: Colors.transparent,
          isScrollControlled: true,
          builder: (ctx) => const PremiumPlanPromptSheet(),
        );
      }
      return;
    }

    if (otherUserId == null || otherUserId!.isEmpty) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No user ID found for this user.')),
        );
      }
      return;
    }

    final currentUserId = FirebaseAuth.instance.currentUser?.uid;
    if (currentUserId == otherUserId) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('You cannot chat with yourself.')),
        );
      }
      return;
    }

    if (context.mounted) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder:
              (context) => ChatScreen(
                otherUserId: otherUserId!,
                otherUserName: otherUserName ?? 'User',
              ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasPhone = phone != null && phone!.trim().isNotEmpty;

    return Container(
      padding: const EdgeInsets.all(BuddyTheme.spacingMd),
      child: SafeArea(
        child:
            hasPhone
                ? Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _handleCall(context),
                        icon: const Icon(Icons.phone),
                        label: const Text('Call'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: BuddyTheme.primaryColor,
                        ),
                      ),
                    ),
                    const SizedBox(width: BuddyTheme.spacingMd),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () => _handleMessage(context),
                        icon: const Icon(Icons.chat),
                        label: const Text('Message'),
                      ),
                    ),
                  ],
                )
                : SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () => _handleMessage(context),
                    icon: const Icon(Icons.chat),
                    label: const Text('Message'),
                  ),
                ),
      ),
    );
  }
}
