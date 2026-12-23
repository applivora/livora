import 'package:flutter/material.dart';
import 'package:buddy/config/livora_tokens.dart';
import 'package:buddy/models/living.dart';
import 'package:buddy/models/onboarding_draft.dart';
import 'package:buddy/screens/home/preferences_screen.dart';
import 'package:buddy/screens/living/checklist_screen.dart';
import 'package:buddy/screens/vibe/vibe_check_screen.dart';
import 'package:buddy/services/living_service.dart';
import 'package:buddy/services/vibe_match_service.dart';
import 'package:buddy/services/vibe_profile_service.dart';
import 'package:buddy/widgets/livora/lv_section.dart';

/// The one most useful thing to do next, or nothing.
class NextStepCard extends StatefulWidget {
  final OnboardingDraft prefs;

  const NextStepCard({super.key, required this.prefs});

  @override
  State<NextStepCard> createState() => _NextStepCardState();
}

class _NextStepCardState extends State<NextStepCard> {
  late final Stream<ChecklistState> _checklist = LivingService.checklist();
  bool _checked = false;
  VibeProfile? _vibe;

  @override
  void initState() {
    super.initState();
    VibeProfileService().changes.addListener(_loadVibe);
    _loadVibe();
  }

  @override
  void dispose() {
    VibeProfileService().changes.removeListener(_loadVibe);
    super.dispose();
  }

  Future<void> _loadVibe() async {
    try {
      final vibe = await VibeProfileService().mine();
      if (!mounted) return;
      setState(() {
        _vibe = vibe;
        _checked = true;
      });
    } catch (e) {
      debugPrint('Could not check vibe: $e');
    }
  }

  void _open(Widget screen) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => screen));

  Widget _card(IconData icon, String title, String text, VoidCallback onTap) =>
      Padding(
        padding: const EdgeInsets.only(top: LivoraTokens.space16),
        child: LvTile(icon: icon, title: title, subtitle: text, onTap: onTap),
      );

  @override
  Widget build(BuildContext context) {
    final prefs = widget.prefs;
    // Businesses are not looking for a home
    if (prefs.goal == 'business') return const SizedBox.shrink();
    if (!prefs.hasPlace) {
      return _card(
        Icons.place_outlined,
        'Finish your setup',
        'Add your area and budget to see places that fit.',
        () => _open(PreferencesScreen(prefs: prefs)),
      );
    }
    if (!_checked) return const SizedBox.shrink();
    if (_vibe == null) {
      return _card(
        Icons.auto_awesome_outlined,
        'Take the Vibe Check',
        "One minute, then see who you'd get along with.",
        () => _open(const VibeCheckScreen()),
      );
    }
    return StreamBuilder(
      stream: _checklist,
      builder: (context, snapshot) {
        final state = snapshot.data;
        final items = checklistFor(prefs.persona);
        if (state == null || state.finished(items)) {
          return const SizedBox.shrink();
        }
        return _card(
          Icons.checklist,
          'Your move-in checklist',
          '${state.doneOf(items)} of ${items.length} done',
          () => _open(ChecklistScreen(persona: prefs.persona)),
        );
      },
    );
  }
}
