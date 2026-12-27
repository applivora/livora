import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:buddy/config/livora_tokens.dart';
import 'package:buddy/widgets/livora/lv_button.dart';

const supportEmail = 'livora.app@gmail.com';

class PrivacyPolicyPage extends StatelessWidget {
  const PrivacyPolicyPage({super.key});

  static const _sections = [
    (
      'What we collect',
      'Your name, phone number or email, and profile photo. What you post: '
          'listings, photos, messages, reviews and reports. Your answers about '
          'area, budget and lifestyle. Your location, only when you allow it. '
          'Your age, because Livora is only for adults.',
    ),
    (
      'How we use it',
      'To show you homes, services and people that fit, to let members contact '
          'each other, to take payments, to stop fraud, and to improve the app.',
    ),
    (
      'What other members see',
      'Your name, profile photo, badges and listings. Your Vibe Check answers '
          'are used to work out matches. A phone number shows only on a listing '
          'where you chose to share it.',
    ),
    (
      'ID photos',
      'If you ask for an ID badge, a Livora team member checks your photo by '
          'hand. Other members never see it. Deleting your account deletes it.',
    ),
    (
      'Shared homes',
      'Expenses, rent status and chores in a shared home are visible to '
          'everyone in that home, and to nobody else in the app.',
    ),
    (
      'Services we rely on',
      'Google Firebase stores accounts, data and photos. Razorpay handles '
          'payments, so we never see your card details. MapTiler and Google '
          'provide maps. Google AdMob shows some ads and may use an advertising '
          'ID, which you can reset in your phone settings. An email provider '
          'delivers verification codes.',
    ),
    (
      'Brand banners',
      'Some banners are paid for by brands and marked Sponsored. We count views '
          'and taps. We do not give brands your name or contact details.',
    ),
    (
      'Deleting your data',
      'Go to Settings, then Delete My Account. It removes your profile, '
          'listings, ID photo and settings. We keep payment records and safety '
          'reports. Messages you sent stay in other people\'s chats, and shared '
          'homes keep their expense history without your name. If you used your '
          'free listing, we keep a scrambled code made from your phone number, '
          'only so the same number cannot get another one. Photos uploaded '
          'by older versions of the app may need a request by email.',
    ),
    (
      'Your choices',
      'You can edit your profile, turn off notifications, and take away '
          'location access at any time. Email us to ask what we hold about you '
          'or to correct it.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Scaffold(
      backgroundColor: t.bg,
      appBar: AppBar(title: const Text('Privacy policy')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: ListView(
            padding: const EdgeInsets.all(LivoraTokens.space16),
            children: [
              for (final (title, text) in _sections) ...[
                Semantics(header: true, child: Text(title, style: t.heading)),
                const SizedBox(height: LivoraTokens.space4),
                Text(text, style: t.body.copyWith(color: t.textSecondary)),
                const SizedBox(height: LivoraTokens.space24),
              ],
              LvButton(
                label: 'Email $supportEmail',
                style: LvButtonStyle.secondary,
                onPressed:
                    () => launchUrl(
                      Uri(
                        scheme: 'mailto',
                        path: supportEmail,
                        query: 'subject=Privacy',
                      ),
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
