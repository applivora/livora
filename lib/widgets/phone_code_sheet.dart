import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:buddy/config/livora_tokens.dart';
import 'package:buddy/services/verification_service.dart';
import 'package:buddy/widgets/livora/lv_button.dart';

/// Adds a phone number to the signed-in account with an SMS code.
/// Returns true once it is verified.
Future<bool> showPhoneCodeSheet(BuildContext context) async =>
    await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: context.tokens.surface,
      builder: (_) {
        final service = VerificationService();
        return PhoneCodeSheet(
          request: service.requestPhoneCode,
          verify: service.verifyPhoneCode,
        );
      },
    ) ??
    false;

class PhoneCodeSheet extends StatefulWidget {
  /// Returns null when Android confirmed the number without a code.
  final Future<String?> Function(String phone) request;
  final Future<void> Function(String verificationId, String code) verify;

  const PhoneCodeSheet({
    super.key,
    required this.request,
    required this.verify,
  });

  @override
  State<PhoneCodeSheet> createState() => _PhoneCodeSheetState();
}

class _PhoneCodeSheetState extends State<PhoneCodeSheet> {
  final _phone = TextEditingController();
  final _code = TextEditingController();
  String? _verificationId;
  String? _error;

  @override
  void dispose() {
    _phone.dispose();
    _code.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _error = null);
    try {
      await action();
    } on FirebaseAuthException catch (e) {
      _fail(switch (e.code) {
        'invalid-phone-number' => 'Enter a valid phone number.',
        'invalid-verification-code' => 'That code is not right. Try again.',
        'session-expired' => 'That code has expired. Send a new one.',
        'credential-already-in-use' =>
          'Another Livora account already uses this number.',
        'requires-recent-login' => 'Sign out, sign in again, then retry.',
        'too-many-requests' => 'Too many tries. Try again later.',
        _ => null,
      });
    } catch (e) {
      debugPrint('Phone verification failed: $e');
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
    final id = await widget.request('+91${_phone.text}');
    if (!mounted) return;
    if (id == null) return Navigator.pop(context, true);
    _code.clear();
    setState(() => _verificationId = id);
  });

  Future<void> _verify() => _run(() async {
    await widget.verify(_verificationId!, _code.text);
    if (mounted) Navigator.pop(context, true);
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final sent = _verificationId != null;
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
          Text(sent ? 'Enter your code' : 'Verify your phone', style: t.title),
          const SizedBox(height: LivoraTokens.space8),
          Text(
            sent
                ? 'We sent 6 digits to +91 ${_phone.text}.'
                : 'We will text you a 6-digit code.',
            style: t.body,
          ),
          const SizedBox(height: LivoraTokens.space16),
          TextField(
            key: ValueKey(sent ? 'code' : 'phone'),
            controller: sent ? _code : _phone,
            autofocus: true,
            keyboardType: sent ? TextInputType.number : TextInputType.phone,
            autofillHints: [
              sent
                  ? AutofillHints.oneTimeCode
                  : AutofillHints.telephoneNumberNational,
            ],
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(sent ? 6 : 10),
            ],
            decoration: InputDecoration(
              labelText: sent ? '6-digit code' : 'Phone',
              prefixText: sent ? null : '+91 ',
            ),
            onChanged: (_) => setState(() {}),
          ),
          if (_error case final message?) ...[
            const SizedBox(height: LivoraTokens.space12),
            Semantics(
              liveRegion: true,
              child: Text(message, style: t.body.copyWith(color: t.danger)),
            ),
          ],
          const SizedBox(height: LivoraTokens.space16),
          if (sent) ...[
            LvButton(
              label: 'Verify',
              onPressed: _code.text.length == 6 ? _verify : null,
            ),
            LvButton(
              label: 'Change number',
              style: LvButtonStyle.text,
              onPressed: () async => setState(() => _verificationId = null),
            ),
          ] else
            LvButton(
              label: 'Send code',
              onPressed: _phone.text.length == 10 ? _request : null,
            ),
        ],
      ),
    );
  }
}
