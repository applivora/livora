import 'package:flutter/material.dart';

/// Shows a progress dialog that the user cannot dismiss (tap outside or the
/// back button). Close it with `Navigator.of(context).pop()` once the work
/// finishes. Submit flows rely on this dialog being on top while they run, so
/// it must not disappear underneath them.
void showBlockingProgress(BuildContext context, String message) {
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder:
        (context) => PopScope(
          canPop: false,
          child: AlertDialog(
            content: SizedBox(
              width: double.maxFinite,
              child: Row(
                children: [
                  const CircularProgressIndicator(),
                  const SizedBox(width: 16),
                  Expanded(child: Text(message)),
                ],
              ),
            ),
          ),
        ),
  );
}
