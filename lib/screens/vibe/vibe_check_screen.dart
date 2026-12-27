import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lottie/lottie.dart';
import 'package:share_plus/share_plus.dart';
import 'package:buddy/config/age.dart';
import 'package:buddy/config/livora_tokens.dart';
import 'package:buddy/models/vibe_questions.dart';
import 'package:buddy/services/age_service.dart';
import 'package:buddy/services/analytics_service.dart';
import 'package:buddy/services/vibe_match_service.dart';
import 'package:buddy/services/vibe_profile_service.dart';
import 'package:buddy/widgets/livora/lv_button.dart';
import 'package:buddy/widgets/livora/lv_option_card.dart';
import 'package:buddy/widgets/livora/lv_step_scaffold.dart';

/// Intro, ten questions, deal-breakers and a result card.
class VibeCheckScreen extends StatefulWidget {
  const VibeCheckScreen({super.key});

  @override
  State<VibeCheckScreen> createState() => _VibeCheckScreenState();
}

class _VibeCheckScreenState extends State<VibeCheckScreen> {
  static const _intro = -1;
  static final _dealbreakerStep = vibeQuestions.length;
  static final _resultStep = vibeQuestions.length + 1;

  int _step = _intro;
  final Map<String, int> _answers = {};
  final List<String> _dealbreakers = [];
  final _age = TextEditingController();
  int? _knownAge;
  bool _hasProfile = false;
  bool _loading = true;
  bool _advancing = false;
  String? _ageError;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final mine = await VibeProfileService().mine();
      final age = await AgeService.age();
      if (!mounted) return;
      _knownAge = (age ?? 0) >= kMinimumAge ? age : null;
      if (mine != null) {
        _hasProfile = true;
        _answers.addAll(mine.answers);
        _dealbreakers.addAll(mine.dealbreakers);
      }
    } catch (e) {
      debugPrint('Could not load vibe: $e');
    }
    if (mounted) setState(() => _loading = false);
  }

  @override
  void dispose() {
    _age.dispose();
    super.dispose();
  }

  void _say(String message) => ScaffoldMessenger.of(
    context,
  ).showSnackBar(SnackBar(content: Text(message)));

  Future<void> _start() async {
    if (_knownAge == null) {
      final age = int.tryParse(_age.text.trim());
      if (age == null || age < kMinimumAge || age > 100) {
        setState(
          () => _ageError = 'You need to be $kMinimumAge or older',
        );
        return;
      }
      try {
        await AgeService.setAge(age);
        _knownAge = age;
      } catch (e) {
        _say('Could not save. Check your connection.');
        return;
      }
    }
    if (mounted) setState(() => _step = 0);
  }

  Future<void> _answer(String key, int value) async {
    if (_advancing) return;
    _advancing = true;
    setState(() => _answers[key] = value);
    await Future<void>.delayed(context.motion(LivoraTokens.pageMotion));
    _advancing = false;
    if (mounted) setState(() => _step++);
  }

  void _toggleDealbreaker(String key) {
    setState(() {
      if (_dealbreakers.remove(key)) return;
      if (_dealbreakers.length == 2) {
        _say('Pick up to two');
        return;
      }
      _dealbreakers.add(key);
    });
  }

  Future<void> _save() async {
    try {
      await VibeProfileService().save(_answers, _dealbreakers);
      HapticFeedback.mediumImpact();
      AnalyticsService.log('vibe_complete', {'answered': _answers.length});
      if (mounted) setState(() => _step = _resultStep);
    } catch (e) {
      debugPrint('Could not save vibe: $e');
      if (mounted) _say('Could not save. Check your connection.');
    }
  }

  Future<void> _delete() async {
    try {
      await VibeProfileService().delete();
      if (!mounted) return;
      _say('Your vibe is deleted');
      Navigator.pop(context);
    } catch (e) {
      if (mounted) _say('Could not delete. Try again.');
    }
  }

  void _back() {
    if (_step == _intro || _step == _resultStep) {
      Navigator.pop(context);
    } else {
      setState(() => _step--);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return PopScope(
      canPop: _step == _intro || _step == _resultStep,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: switch (_step) {
        _intro => _introStep(),
        final s when s == _resultStep => _result(),
        final s when s == _dealbreakerStep => _dealbreakerList(),
        _ => _question(vibeQuestions[_step]),
      },
    );
  }

  Widget _introStep() => LvStepScaffold(
    title: _hasProfile ? 'Your vibe' : 'Take the 1-minute Vibe Check',
    subtitle:
        'Other Livora members can see your vibe. You can edit or delete it any time.',
    onBack: _back,
    actions: [
      LvButton(label: _hasProfile ? 'Edit answers' : 'Start', onPressed: _start),
      if (_hasProfile)
        LvButton(
          label: 'Delete my vibe',
          style: LvButtonStyle.text,
          onPressed: _delete,
        ),
    ],
    children: [
      if (_knownAge == null)
        TextField(
          controller: _age,
          keyboardType: TextInputType.number,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(3),
          ],
          decoration: InputDecoration(
            labelText: 'Your age',
            helperText: 'Kept private',
            errorText: _ageError,
          ),
        ),
    ],
  );

  Widget _question(VibeQuestion q) {
    final t = context.tokens;
    return LvStepScaffold(
      key: ValueKey(q.key),
      title: q.question,
      onBack: _back,
      children: [
        Semantics(
          label: 'Question ${_step + 1} of ${vibeQuestions.length}',
          child: Wrap(
            spacing: LivoraTokens.space8,
            children: [
              for (var i = 0; i < vibeQuestions.length; i++)
                Icon(
                  Icons.circle,
                  size: 10,
                  color: i <= _step ? t.vibe : t.border,
                ),
            ],
          ),
        ),
        const SizedBox(height: LivoraTokens.space16),
        if (_step == vibeQuestions.length ~/ 2) ...[
          Text(
            'Halfway there. Your future flatmate says thanks 🙏',
            style: t.label,
          ),
          const SizedBox(height: LivoraTokens.space12),
        ],
        for (var i = 0; i < q.options.length; i++)
          LvOptionCard(
            emoji: q.options[i].emoji,
            label: q.options[i].label,
            selected: _answers[q.key] == i,
            onTap: () => _answer(q.key, i),
          ),
      ],
    );
  }

  Widget _dealbreakerList() => LvStepScaffold(
    title: 'Any deal-breakers?',
    subtitle: 'Pick up to two, or none.',
    onBack: _back,
    actions: [LvButton(label: 'See my vibe', onPressed: _save)],
    children: [
      for (final q in vibeQuestions)
        LvOptionCard(
          emoji: q.options[_answers[q.key] ?? 0].emoji,
          label: q.topic[0].toUpperCase() + q.topic.substring(1),
          selected: _dealbreakers.contains(q.key),
          onTap: () => _toggleDealbreaker(q.key),
        ),
    ],
  );

  Widget _result() {
    final t = context.tokens;
    final titles = vibeTitles(_answers);
    return LvStepScaffold(
      title: "That's your vibe",
      actions: [
        LvButton(label: 'Done', onPressed: () async => Navigator.pop(context)),
        LvButton(
          label: 'Share',
          style: LvButtonStyle.text,
          onPressed:
              () => Share.share('My Livora vibe: ${titles.join(' · ')}'),
        ),
      ],
      children: [
        ExcludeSemantics(
          child: Lottie.asset(
            'assets/animations/success.json',
            height: 160,
            repeat: false,
            animate: !MediaQuery.of(context).disableAnimations,
          ),
        ),
        for (final title in titles)
          Padding(
            padding: const EdgeInsets.only(bottom: LivoraTokens.space8),
            child: Text(title, style: t.title, textAlign: TextAlign.center),
          ),
      ],
    );
  }
}
