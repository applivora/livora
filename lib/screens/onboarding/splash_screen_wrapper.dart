import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:buddy/screens/home/home_page.dart';
import 'package:buddy/screens/onboarding/flow/name_screen.dart';
import 'package:buddy/screens/onboarding/flow/post_signup.dart';
import 'package:buddy/screens/onboarding/splash_screen.dart';
import 'package:buddy/screens/settings/privacy_page.dart' show supportEmail;
import 'package:buddy/services/account_service.dart';
import 'package:buddy/widgets/list_room_form.dart';
import 'package:buddy/services/onboarding_store.dart';
import 'package:buddy/widgets/livora/lv_button.dart';
import 'package:buddy/widgets/livora/lv_empty_state.dart';

enum _Stage { checking, failed, suspended, name, afterSignup, home }

/// Routes a signed-in user: name entry, the post sign-up step, or home.
class SplashScreenWrapper extends StatefulWidget {
  const SplashScreenWrapper({super.key});

  @override
  State<SplashScreenWrapper> createState() => _SplashScreenWrapperState();
}

class _SplashScreenWrapperState extends State<SplashScreenWrapper> {
  _Stage _stage = _Stage.checking;
  String? _goal;

  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _check() async {
    setState(() => _stage = _Stage.checking);
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return; // AuthStateHandler takes over
    try {
      final account = await AccountService.state(user.uid);
      final exists = account.hasProfile;
      if (!mounted) return;
      if (account.suspended) {
        setState(() => _stage = _Stage.suspended);
        return;
      }
      if (exists) {
        // Signing out later must not replay onboarding
        await OnboardingStore.markSeen();
        AccountService.applyDraft().catchError((Object e) {
          debugPrint('Could not save preferences: $e');
        });
      }
      if (mounted) {
        setState(() => _stage = exists ? _Stage.home : _Stage.name);
      }
    } catch (e) {
      debugPrint('Could not load profile: $e');
      if (mounted) setState(() => _stage = _Stage.failed);
    }
  }

  Future<void> _named() async {
    final draft = await OnboardingStore.loadDraft();
    await OnboardingStore.markSeen();
    await OnboardingStore.clearDraft(); // createUserDoc has saved it
    if (!mounted) return;
    final goal = draft?.goal;
    if (goal == 'list_room') return _home(const ListRoomForm());
    if (goal == null) return _home(null);
    setState(() {
      _goal = goal;
      _stage = _Stage.afterSignup;
    });
  }

  void _home(Widget? next) {
    final navigator = Navigator.of(context);
    setState(() => _stage = _Stage.home);
    if (next == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      navigator.push(MaterialPageRoute(builder: (_) => next));
    });
  }

  @override
  Widget build(BuildContext context) => switch (_stage) {
    _Stage.checking => const SplashScreen(),
    _Stage.failed => Scaffold(
      body: LvEmptyState(
        emoji: '📡',
        title: "Can't reach Livora",
        message: 'Check your connection and try again.',
        action: LvButton(label: 'Retry', onPressed: _check),
      ),
    ),
    _Stage.suspended => Scaffold(
      body: LvEmptyState(
        emoji: '🔒',
        title: 'Your account is suspended',
        message: 'If you think this is a mistake, email $supportEmail.',
        action: LvButton(
          label: 'Sign out',
          onPressed: () => FirebaseAuth.instance.signOut(),
        ),
      ),
    ),
    _Stage.name => NameScreen(onDone: _named),
    _Stage.afterSignup => PostSignup(goal: _goal, onDone: _home),
    _Stage.home => const HomeScreen(),
  };
}
