import 'package:flutter/material.dart';
import 'package:buddy/config/livora_tokens.dart';

/// Asks the user to type DELETE. Returns true once [delete] has finished.
class DeleteAccountDialog extends StatefulWidget {
  final Future<void> Function() delete;

  const DeleteAccountDialog({super.key, required this.delete});

  @override
  State<DeleteAccountDialog> createState() => _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends State<DeleteAccountDialog> {
  final _typed = TextEditingController();
  bool _busy = false;
  bool _failed = false;

  @override
  void dispose() {
    _typed.dispose();
    super.dispose();
  }

  Future<void> _delete() async {
    setState(() {
      _busy = true;
      _failed = false;
    });
    try {
      await widget.delete();
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      debugPrint('Account deletion failed: $e');
      if (mounted) {
        setState(() {
          _busy = false;
          _failed = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final ready = _typed.text.trim().toUpperCase() == 'DELETE' && !_busy;
    return PopScope(
      canPop: !_busy,
      child: AlertDialog(
        scrollable: true,
        title: Text('Delete your account?', style: t.title),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'This removes your profile, listings, ID photo and settings. Any '
              'active plan ends too. It cannot be undone.',
              style: t.body,
            ),
            const SizedBox(height: LivoraTokens.space12),
            Text(
              'We keep payment records and safety reports. Messages you sent '
              'stay in other people\'s chats.',
              style: t.label,
            ),
            const SizedBox(height: LivoraTokens.space16),
            TextField(
              controller: _typed,
              enabled: !_busy,
              autocorrect: false,
              textCapitalization: TextCapitalization.characters,
              style: t.body,
              decoration: const InputDecoration(
                labelText: 'Type DELETE to confirm',
              ),
              onChanged: (_) => setState(() {}),
            ),
            if (_failed) ...[
              const SizedBox(height: LivoraTokens.space12),
              Text(
                'Could not finish deleting. Check your internet and try again.',
                style: t.body.copyWith(color: t.danger),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: _busy ? null : () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: ready ? _delete : null,
            style: TextButton.styleFrom(foregroundColor: t.danger),
            child:
                _busy
                    ? SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: t.danger,
                      ),
                    )
                    : const Text('Delete account'),
          ),
        ],
      ),
    );
  }
}
