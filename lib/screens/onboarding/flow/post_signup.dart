import 'package:flutter/material.dart';
import 'package:buddy/screens/vibe/vibe_check_screen.dart';
import 'package:buddy/services/analytics_service.dart';
import 'package:buddy/widgets/list_hostel_form.dart';
import 'package:buddy/widgets/list_service_form.dart';
import 'package:buddy/widgets/livora/lv_button.dart';
import 'package:buddy/widgets/livora/lv_option_card.dart';
import 'package:buddy/widgets/livora/lv_step_scaffold.dart';

/// The step after sign-up: Vibe Check for seekers, listing type for owners.
class PostSignup extends StatelessWidget {
  final String? goal;

  /// Called to go home, optionally opening a screen on top of it.
  final void Function(Widget? next) onDone;

  const PostSignup({super.key, required this.goal, required this.onDone});

  @override
  Widget build(BuildContext context) {
    if (goal == 'business') {
      return LvStepScaffold(
        title: 'What are you listing?',
        actions: [
          LvButton(
            label: 'Maybe later',
            style: LvButtonStyle.text,
            onPressed: () async => onDone(null),
          ),
        ],
        children: [
          LvOptionCard(
            emoji: '🏢',
            label: 'A PG or hostel',
            selected: false,
            onTap: () => onDone(const ListHostelForm()),
          ),
          LvOptionCard(
            emoji: '🧺',
            label: 'A service',
            helper: 'Mess, laundry, library and more',
            selected: false,
            onTap: () => onDone(const ListServiceForm()),
          ),
        ],
      );
    }
    return LvStepScaffold(
      title: 'Want better flatmates?',
      subtitle: 'Ten quick questions, then see how well you match with people.',
      actions: [
        LvButton(
          label: 'Take the Vibe Check',
          onPressed: () async => onDone(const VibeCheckScreen()),
        ),
        const SizedBox(height: 8),
        LvButton(
          label: 'Maybe later',
          style: LvButtonStyle.secondary,
          onPressed: () async {
            AnalyticsService.log('vibe_skipped', {'answered': 0});
            onDone(null);
          },
        ),
      ],
      children: const [
        Text('✨', textAlign: TextAlign.center, style: TextStyle(fontSize: 64)),
      ],
    );
  }
}
