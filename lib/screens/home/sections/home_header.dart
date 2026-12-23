import 'package:flutter/material.dart';
import 'package:buddy/config/livora_tokens.dart';
import 'package:buddy/widgets/listing/listing_photo.dart';
import 'package:buddy/widgets/livora/lv_section.dart';

/// Name and area on the left, messages and profile on one line on the right.
class HomeHeader extends StatelessWidget {
  final String name;
  final String photo;
  final String place;
  final VoidCallback onPlace;
  final VoidCallback onMessages;
  final VoidCallback onProfile;

  const HomeHeader({
    super.key,
    required this.name,
    required this.photo,
    required this.place,
    required this.onPlace,
    required this.onMessages,
    required this.onProfile,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final first = name.split(RegExp(r'\s+')).first;
    return Row(
      children: [
        Expanded(
          child: Semantics(
            button: true,
            hint: 'Change your area or budget',
            child: InkWell(
              onTap: onPlace,
              borderRadius: BorderRadius.circular(LivoraTokens.radiusInput),
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  minHeight: LivoraTokens.minTouch,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      first.isEmpty ? 'Hello' : 'Hi, $first',
                      style: t.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Row(
                      children: [
                        Icon(
                          Icons.place_outlined,
                          size: 16,
                          color: t.primaryText,
                        ),
                        const SizedBox(width: LivoraTokens.space4),
                        Flexible(
                          child: Text(
                            place.isEmpty ? 'Set your area' : place,
                            style: t.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Icon(
                          Icons.keyboard_arrow_down,
                          size: 18,
                          color: t.textSecondary,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: LivoraTokens.space12),
        LvRoundButton(
          icon: Icons.chat_bubble_outline,
          label: 'Messages',
          onPressed: onMessages,
        ),
        const SizedBox(width: LivoraTokens.space8),
        Semantics(
          button: true,
          label: 'Profile',
          child: InkResponse(
            onTap: onProfile,
            radius: 28,
            child: PersonAvatar(
              url: photo,
              name: name,
              size: LvRoundButton.size,
            ),
          ),
        ),
      ],
    );
  }
}
