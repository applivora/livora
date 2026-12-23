import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';
import 'package:buddy/config/launch_cities.dart';
import 'package:buddy/config/livora_tokens.dart';
import 'package:buddy/models/onboarding_draft.dart';
import 'package:buddy/screens/auth/authentication_options.dart';
import 'package:buddy/screens/onboarding/flow/where_fields.dart';
import 'package:buddy/services/account_service.dart';
import 'package:buddy/services/analytics_service.dart';
import 'package:buddy/services/onboarding_store.dart';
import 'package:buddy/widgets/livora/lv_button.dart';
import 'package:buddy/widgets/livora/lv_option_card.dart';
import 'package:buddy/widgets/livora/lv_step_scaffold.dart';

/// Where a signed-out visitor starts: onboarding the first time, sign-in after.
class OnboardingEntry extends StatefulWidget {
  /// The web has its own landing page, so it skips the welcome step.
  final bool skipWelcome;

  const OnboardingEntry({super.key, this.skipWelcome = false});

  @override
  State<OnboardingEntry> createState() => _OnboardingEntryState();
}

class _OnboardingEntryState extends State<OnboardingEntry> {
  late final Future<(bool, OnboardingDraft?)> _state = _load();

  Future<(bool, OnboardingDraft?)> _load() async => (
    await OnboardingStore.seen(),
    await OnboardingStore.loadDraft(),
  );

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _state,
    builder: (context, snapshot) {
      if (snapshot.hasError) return const AuthOptionsPage();
      final data = snapshot.data;
      if (data == null) {
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
      final (seen, draft) = data;
      if (seen) return const AuthOptionsPage();
      return OnboardingFlow(draft: draft, skipWelcome: widget.skipWelcome);
    },
  );
}

enum _Step { welcome, goal, persona, where, save }

class OnboardingFlow extends StatefulWidget {
  final OnboardingDraft? draft;
  final bool skipWelcome;

  const OnboardingFlow({super.key, this.draft, this.skipWelcome = false});

  @override
  State<OnboardingFlow> createState() => _OnboardingFlowState();
}

class _OnboardingFlowState extends State<OnboardingFlow> {
  late final OnboardingDraft _draft = widget.draft ?? OnboardingDraft();
  final _whereKey = GlobalKey<WhereFieldsState>();
  late _Step _step = _resumeStep();

  _Step _resumeStep() {
    final d = widget.draft;
    if (d?.goal == null) {
      return widget.skipWelcome ? _Step.goal : _Step.welcome;
    }
    if (!d!.isSeeker) return _Step.save;
    if (d.persona == null) return _Step.persona;
    return _Step.where;
  }

  void _go(_Step step) {
    OnboardingStore.saveDraft(_draft);
    if (step != _Step.welcome) {
      AnalyticsService.log('onboarding_step', {
        'step': step.name,
        'goal': _draft.goal,
      });
    }
    if (step == _Step.save) OnboardingStore.markSeen();
    FocusScope.of(context).unfocus();
    setState(() => _step = step);
  }

  void _back() {
    switch (_step) {
      case _Step.welcome:
        break;
      case _Step.goal:
        if (!widget.skipWelcome) {
          _go(_Step.welcome);
        } else {
          Navigator.maybePop(context);
        }
      case _Step.persona:
        _go(_Step.goal);
      case _Step.where:
        _go(_Step.persona);
      case _Step.save:
        _go(_draft.isSeeker ? _Step.where : _Step.goal);
    }
  }

  void _finishWhere() {
    _whereKey.currentState?.apply();
    _go(_Step.save);
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop:
        _step == _Step.welcome || (_step == _Step.goal && widget.skipWelcome),
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) _back();
    },
    child: AnimatedSwitcher(
      duration: context.motion(LivoraTokens.pageMotion),
      child: KeyedSubtree(key: ValueKey(_step), child: _buildStep()),
    ),
  );

  Widget _buildStep() => switch (_step) {
    _Step.welcome => _welcome(),
    _Step.goal => _goal(),
    _Step.persona => _persona(),
    _Step.where => _where(),
    _Step.save => _save(),
  };

  void _signInInstead() => Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => const AuthOptionsPage()),
  );

  Widget _welcome() => LvStepScaffold(
    title: 'Find your place. Find your people. Live easy.',
    actions: [
      LvButton(label: "Let's go", onPressed: () async => _go(_Step.goal)),
      LvButton(
        label: 'I already have an account',
        style: LvButtonStyle.text,
        onPressed: () async => _signInInstead(),
      ),
    ],
    children: [
      ExcludeSemantics(
        child: Lottie.asset(
          'assets/animations/Room.json',
          height: 240,
          animate: !MediaQuery.of(context).disableAnimations,
        ),
      ),
    ],
  );

  Widget _goal() {
    Widget card(String value, String emoji, String label) => LvOptionCard(
      emoji: emoji,
      label: label,
      selected: _draft.goal == value,
      onTap: () {
        _draft.goal = value;
        _go(_draft.isSeeker ? _Step.persona : _Step.save);
      },
    );
    return LvStepScaffold(
      title: 'What brings you here?',
      progress: 0.25,
      onBack: widget.skipWelcome ? null : _back,
      children: [
        card('room', '🛏️', 'I need a room'),
        card('flatmate', '🧑‍🤝‍🧑', 'I need a flatmate'),
        card('list_room', '🏠', 'I have a room to fill'),
        card('business', '🏢', 'I run a PG or service'),
      ],
    );
  }

  Widget _persona() {
    Widget card(String value, String emoji, String label) => LvOptionCard(
      emoji: emoji,
      label: label,
      selected: _draft.persona == value,
      onTap: () {
        _draft.persona = value;
        _go(_Step.where);
      },
    );
    return LvStepScaffold(
      title: "What's your day like?",
      progress: 0.5,
      onBack: _back,
      children: [
        card('student', '🎓', 'Studying'),
        card('working', '💼', 'Working'),
        card('both', '🚀', 'Bit of both'),
      ],
    );
  }

  Widget _where() => LvStepScaffold(
    title: 'Where and how much?',
    subtitle: 'All optional.',
    progress: 0.75,
    onBack: _back,
    actions: [
      LvButton(label: 'Continue', onPressed: () async => _finishWhere()),
    ],
    children: [WhereFields(key: _whereKey, draft: _draft)],
  );

  Future<void> _google() async {
    try {
      final signedIn = await AccountService.signInWithGoogle();
      // When this flow is the root screen, signing in replaces it
      if (signedIn && mounted) {
        Navigator.pushNamedAndRemoveUntil(context, '/', (_) => false);
      }
    } catch (e) {
      debugPrint('Google sign-in failed: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Google sign-in failed. Try again.')),
        );
      }
    }
  }

  Widget _save() {
    final t = context.tokens;
    String? cityName;
    for (final city in launchCities) {
      if (city.id == _draft.cityId) cityName = city.name;
    }
    return LvStepScaffold(
      title: 'Save your setup',
      subtitle: 'Used to personalise your feed and matches.',
      progress: 1,
      onBack: _back,
      actions: [
        LvButton(label: 'Continue with Google', onPressed: _google),
        const SizedBox(height: LivoraTokens.space8),
        LvButton(
          label: 'Continue with phone',
          style: LvButtonStyle.secondary,
          onPressed: () async {
            Navigator.pushNamed(context, '/phone-verification');
          },
        ),
      ],
      children: [
        Container(
          padding: const EdgeInsets.all(LivoraTokens.space16),
          decoration: BoxDecoration(
            color: t.surface,
            borderRadius: BorderRadius.circular(LivoraTokens.radiusCard),
            border: Border.all(color: t.border),
          ),
          child: Text(_draft.summary(cityName), style: t.heading),
        ),
      ],
    );
  }
}
