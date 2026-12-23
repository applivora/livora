import 'dart:async';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:buddy/config/livora_tokens.dart';
import 'package:buddy/services/verification_service.dart';
import 'package:buddy/widgets/livora/lv_button.dart';

/// Verifies an email with a 6-digit code. Returns true once it is verified.
Future<bool> showEmailCodeSheet(BuildContext context) async {
  final service = VerificationService();
  return await showModalBottomSheet<bool>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        showDragHandle: true,
        backgroundColor: context.tokens.surface,
        builder:
            (_) => EmailCodeSheet(
              accountEmail: FirebaseAuth.instance.currentUser?.email ?? '',
              request: service.requestEmailCode,
              verify: service.verifyEmailCode,
              sendLink: service.sendEmailLink,
            ),
      ) ??
      false;
}

class EmailCodeSheet extends StatefulWidget {
  /// Empty when the account has no email yet, for example phone sign-ups.
  final String accountEmail;
  final Future<bool> Function(String email) request;
  final Future<void> Function(String code) verify;
  final Future<void> Function(String email) sendLink;

  const EmailCodeSheet({
    super.key,
    required this.accountEmail,
    required this.request,
    required this.verify,
    required this.sendLink,
  });

  @override
  State<EmailCodeSheet> createState() => _EmailCodeSheetState();
}

class _EmailCodeSheetState extends State<EmailCodeSheet> {
  late final _email = TextEditingController(text: widget.accountEmail);
  final _code = TextEditingController();
  Timer? _timer;
  int _wait = 0;
  bool _sent = false;
  String? _error;
  String? _note;

  @override
  void dispose() {
    _timer?.cancel();
    _email.dispose();
    _code.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _error = null;
      _note = null;
    });
    try {
      await action();
    } on FirebaseFunctionsException catch (e) {
      // The server sends readable text except for its own faults
      _fail(
        const ['internal', 'not-found', 'unknown'].contains(e.code)
            ? null
            : e.message,
      );
    } on FirebaseAuthException catch (e) {
      _fail(switch (e.code) {
        'requires-recent-login' => 'Sign out, sign in again, then retry.',
        'invalid-email' => 'Enter a valid email address.',
        'email-already-in-use' =>
          'Another Livora account already uses this email.',
        'too-many-requests' => 'Too many tries. Try again later.',
        _ => null,
      });
    } catch (e) {
      debugPrint('Email verification failed: $e');
      _fail(null);
    }
  }

  void _fail(String? message) {
    if (!mounted) return;
    setState(
      () =>
          _error =
              message ?? 'Something went wrong. Check your internet and retry.',
    );
  }

  Future<void> _request() => _run(() async {
    final verified = await widget.request(_email.text.trim());
    if (!mounted) return;
    if (verified) return Navigator.pop(context, true);
    _code.clear();
    setState(() {
      _sent = true;
      _wait = 60;
    });
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      setState(() => _wait--);
      if (_wait <= 0) timer.cancel();
    });
  });

  Future<void> _verify() => _run(() async {
    await widget.verify(_code.text);
    if (mounted) Navigator.pop(context, true);
  });

  Future<void> _link() => _run(() async {
    await widget.sendLink(_email.text.trim());
    if (mounted) {
      setState(
        () => _note = 'Link sent. Open it, then come back to this page.',
      );
    }
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        LivoraTokens.space24,
        0,
        LivoraTokens.space24,
        LivoraTokens.space24 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(_sent ? 'Enter your code' : 'Verify your email', style: t.title),
          const SizedBox(height: LivoraTokens.space8),
          Text(
            _sent
                ? 'We sent 6 digits to ${_email.text.trim()}. '
                    'Look in spam too.'
                : 'We will email you a 6-digit code.',
            style: t.body,
          ),
          const SizedBox(height: LivoraTokens.space16),
          if (_sent)
            TextField(
              key: const ValueKey('code'),
              controller: _code,
              autofocus: true,
              keyboardType: TextInputType.number,
              autofillHints: const [AutofillHints.oneTimeCode],
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(6),
              ],
              textAlign: TextAlign.center,
              style: t.title.copyWith(letterSpacing: 8),
              decoration: const InputDecoration(labelText: '6-digit code'),
              onChanged: (_) => setState(() {}),
            )
          else
            TextField(
              key: const ValueKey('email'),
              controller: _email,
              readOnly: widget.accountEmail.isNotEmpty,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
              autocorrect: false,
              style: t.body,
              decoration: const InputDecoration(labelText: 'Email'),
              onChanged: (_) => setState(() {}),
            ),
          if (_error ?? _note case final message?) ...[
            const SizedBox(height: LivoraTokens.space12),
            Semantics(
              liveRegion: true,
              child: Text(
                message,
                style: t.body.copyWith(
                  color: _error != null ? t.danger : t.success,
                ),
              ),
            ),
          ],
          const SizedBox(height: LivoraTokens.space16),
          if (_sent) ...[
            LvButton(
              label: 'Verify',
              onPressed: _code.text.length == 6 ? _verify : null,
            ),
            LvButton(
              label: _wait > 0 ? 'Send again in $_wait s' : 'Send again',
              style: LvButtonStyle.text,
              onPressed: _wait > 0 ? null : _request,
            ),
            if (widget.accountEmail.isEmpty)
              LvButton(
                label: 'Change email',
                style: LvButtonStyle.text,
                onPressed: () async => setState(() => _sent = false),
              ),
          ] else
            LvButton(
              label: 'Send code',
              onPressed: _email.text.contains('@') ? _request : null,
            ),
          LvButton(
            label: 'Email me a link instead',
            style: LvButtonStyle.text,
            onPressed: _email.text.contains('@') ? _link : null,
          ),
        ],
      ),
    );
  }
}
