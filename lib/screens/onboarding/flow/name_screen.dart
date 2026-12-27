import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:buddy/services/account_service.dart';
import 'package:buddy/widgets/livora/lv_button.dart';
import 'package:buddy/widgets/livora/lv_step_scaffold.dart';

/// Shown to a signed-in user who has no profile yet.
class NameScreen extends StatefulWidget {
  final VoidCallback onDone;

  const NameScreen({super.key, required this.onDone});

  @override
  State<NameScreen> createState() => _NameScreenState();
}

class _NameScreenState extends State<NameScreen> {
  late final _name = TextEditingController(
    text: FirebaseAuth.instance.currentUser?.displayName ?? '',
  );
  String? _error;
  bool _adult = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Enter your name');
      return;
    }
    if (!_adult) {
      setState(() => _error = 'Livora is only for people aged 18 or older');
      return;
    }
    try {
      await AccountService.createUserDoc(name);
      if (mounted) widget.onDone();
    } catch (e) {
      debugPrint('Could not create profile: $e');
      if (mounted) {
        setState(() => _error = 'Could not save. Check your connection.');
      }
    }
  }

  @override
  Widget build(BuildContext context) => LvStepScaffold(
    title: 'What should we call you?',
    actions: [LvButton(label: 'Continue', onPressed: _submit)],
    children: [
      TextField(
        controller: _name,
        autofocus: true,
        textCapitalization: TextCapitalization.words,
        maxLength: 60,
        decoration: InputDecoration(labelText: 'Name', errorText: _error),
      ),
      CheckboxListTile(
        contentPadding: EdgeInsets.zero,
        controlAffinity: ListTileControlAffinity.leading,
        title: const Text('I am 18 or older'),
        value: _adult,
        onChanged:
            (value) => setState(() {
              _adult = value ?? false;
              _error = null;
            }),
      ),
    ],
  );
}
