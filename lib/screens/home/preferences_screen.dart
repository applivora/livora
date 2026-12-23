import 'package:flutter/material.dart';
import 'package:buddy/config/livora_tokens.dart';
import 'package:buddy/models/onboarding_draft.dart';
import 'package:buddy/screens/onboarding/flow/where_fields.dart';
import 'package:buddy/services/account_service.dart';
import 'package:buddy/widgets/livora/lv_button.dart';
import 'package:buddy/widgets/livora/lv_chip_group.dart';
import 'package:buddy/widgets/livora/lv_step_scaffold.dart';

/// Change what Home is personalised by.
class PreferencesScreen extends StatefulWidget {
  final OnboardingDraft prefs;

  const PreferencesScreen({super.key, required this.prefs});

  @override
  State<PreferencesScreen> createState() => _PreferencesScreenState();
}

class _PreferencesScreenState extends State<PreferencesScreen> {
  // A copy, so leaving without saving changes nothing
  late final _draft = OnboardingDraft.fromJson(widget.prefs.toJson());
  final _where = GlobalKey<WhereFieldsState>();

  Future<void> _save() async {
    _where.currentState?.apply();
    try {
      await AccountService.savePrefs(
        _draft,
      ).timeout(const Duration(seconds: 15));
      if (mounted) Navigator.pop(context);
    } catch (e) {
      debugPrint('Could not save preferences: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not save. Try again.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) => LvStepScaffold(
    title: 'What are you looking for?',
    subtitle: 'Home shows places that fit this.',
    onBack: () => Navigator.pop(context),
    actions: [LvButton(label: 'Save', onPressed: _save)],
    children: [
      LvChipGroup<String>(
        options: const {
          'student': '🎓 Studying',
          'working': '💼 Working',
          'both': '🚀 Bit of both',
        },
        selected: _draft.persona,
        onChanged: (v) => setState(() => _draft.persona = v),
      ),
      const SizedBox(height: LivoraTokens.space16),
      WhereFields(key: _where, draft: _draft),
    ],
  );
}
