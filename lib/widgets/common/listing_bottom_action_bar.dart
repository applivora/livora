import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:buddy/config/category_style.dart';
import 'package:buddy/config/livora_tokens.dart';
import 'package:buddy/services/user_repository.dart';
import 'package:buddy/widgets/listing/listing_card.dart' show PriceText;
import 'package:buddy/widgets/premium_plan_prompt_sheet.dart';
import 'package:buddy/screens/chat/chat_screen.dart';

/// Price and contact buttons that stay at the bottom of a detail page.
class ListingBottomActionBar extends StatelessWidget {
  final String? phone;
  final String? otherUserId;
  final String? otherUserName;
  final String category;
  final String? price;

  /// What the price is for, such as a room type.
  final String? priceNote;

  const ListingBottomActionBar({
    super.key,
    this.phone,
    required this.otherUserId,
    this.otherUserName,
    this.category = 'room',
    this.price,
    this.priceNote,
  });

  void _say(BuildContext context, String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<void> _call(BuildContext context) async {
    if (!await UserRepository.hasActivePlan()) {
      if (context.mounted) {
        showModalBottomSheet<void>(
          context: context,
          backgroundColor: Colors.transparent,
          isScrollControlled: true,
          builder: (ctx) => const PremiumPlanPromptSheet(),
        );
      }
      return;
    }
    await launchUrl(Uri(scheme: 'tel', path: phone!.trim()));
  }

  void _message(BuildContext context) {
    final other = otherUserId ?? '';
    if (other.isEmpty) {
      _say(context, 'This person cannot be messaged.');
    } else if (other == FirebaseAuth.instance.currentUser?.uid) {
      _say(context, 'This is your own listing.');
    } else {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder:
              (_) => ChatScreen(
                otherUserId: other,
                otherUserName: otherUserName ?? 'User',
              ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final style = CategoryStyle.of(category);
    final hasPhone = phone?.trim().isNotEmpty ?? false;
    final large = MediaQuery.textScalerOf(context).scale(1) > 1.4;
    // People call a mess or a plumber; they message about a home
    final callFirst = hasPhone && category == 'service';

    Widget main(IconData icon, String label, VoidCallback onPressed) =>
        FilledButton.icon(
          onPressed: onPressed,
          icon: Icon(icon, size: 20),
          label: Text(label),
          style: FilledButton.styleFrom(
            backgroundColor: style.fill,
            foregroundColor: t.onPrimary,
            minimumSize: const Size(132, LivoraTokens.minTouch),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(LivoraTokens.radiusInput),
            ),
          ),
        );
    Widget side(IconData icon, String label, VoidCallback onPressed) => Padding(
      padding: const EdgeInsets.only(right: LivoraTokens.space8),
      child: IconButton(
        onPressed: onPressed,
        icon: Icon(icon),
        tooltip: label,
        style: IconButton.styleFrom(
          foregroundColor: style.accent(context),
          fixedSize: const Size.square(LivoraTokens.minTouch),
          side: BorderSide(color: t.border),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(LivoraTokens.radiusInput),
          ),
        ),
      ),
    );
    final buttons = [
      if (callFirst)
        side(Icons.chat_bubble_outline, 'Message', () => _message(context))
      else if (hasPhone)
        side(Icons.call_outlined, 'Call', () => _call(context)),
      if (callFirst)
        main(Icons.call, 'Call', () => _call(context))
      else
        main(Icons.chat_bubble, 'Message', () => _message(context)),
    ];
    final cost =
        price == null
            ? null
            : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: PriceText(price!, style: t.section),
                ),
                if (priceNote != null)
                  Text(
                    priceNote!,
                    style: t.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
              ],
            );
    return DecoratedBox(
      decoration: BoxDecoration(
        color: t.surface,
        border: Border(top: BorderSide(color: t.border)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: LivoraTokens.space16,
            vertical: LivoraTokens.space12,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (large && cost != null) ...[
                cost,
                const SizedBox(height: LivoraTokens.space8),
              ],
              Row(
                children: [
                  if (!large && cost != null) ...[
                    Expanded(child: cost),
                    const SizedBox(width: LivoraTokens.space12),
                    ...buttons,
                  ] else ...[
                    ...buttons.take(buttons.length - 1),
                    Expanded(child: buttons.last),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
