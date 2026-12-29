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

  /// When set, the bar uses the compact layout: price on the left,
  /// a round call button and a pill-shaped Message button on the right.
  final String? price;
  final String priceCaption;

  const ListingBottomActionBar({
    super.key,
    this.phone,
    required this.otherUserId,
    this.otherUserName,
    this.price,
    this.priceCaption = 'per month',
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
    if (price != null) return _buildCompact(context, hasPhone);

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

  Widget _buildCompact(BuildContext context, bool hasPhone) {
    const secondary = Color(0xA3EBEBF5);
    return Container(
      decoration: const BoxDecoration(
        color: Color(0xF7121214),
        border: Border(top: BorderSide(color: Color(0x99545458), width: 0.5)),
      ),
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 12),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    price!,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      height: 1.2,
                      fontWeight: FontWeight.w700,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                  Text(
                    priceCaption,
                    style: const TextStyle(color: secondary, fontSize: 14),
                  ),
                ],
              ),
            ),
            if (hasPhone) ...[
              Semantics(
                button: true,
                label: 'Call owner',
                child: Material(
                  color: const Color(0x52767680),
                  shape: const CircleBorder(),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: () => _handleCall(context),
                    child: const SizedBox(
                      width: 50,
                      height: 50,
                      child: Icon(
                        Icons.phone_outlined,
                        color: Colors.white,
                        size: 22,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
            ],
            SizedBox(
              height: 50,
              child: ElevatedButton(
                onPressed: () => _handleMessage(context),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF2A6FE6),
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(horizontal: 26),
                  shape: const StadiumBorder(),
                  textStyle: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                child: const Text('Message'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
