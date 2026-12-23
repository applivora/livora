import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:buddy/config/theme.dart';
import 'package:buddy/widgets/delete_account_dialog.dart';

void main() {
  testWidgets('needs DELETE typed, shows a failure, then succeeds', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var calls = 0;
    bool? result;
    await tester.pumpWidget(
      MaterialApp(
        theme: BuddyTheme.darkTheme,
        builder:
            (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: const TextScaler.linear(2)),
              child: child!,
            ),
        home: Builder(
          builder:
              (context) => TextButton(
                onPressed: () async {
                  result = await showDialog<bool>(
                    context: context,
                    builder:
                        (_) => DeleteAccountDialog(
                          delete: () async {
                            if (++calls == 1) throw Exception('offline');
                          },
                        ),
                  );
                },
                child: const Text('open'),
              ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete account'));
    await tester.pump();
    expect(calls, 0);
    await tester.enterText(find.byType(TextField), 'delete');
    await tester.pump();
    await tester.tap(find.text('Delete account'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Could not finish'), findsOneWidget);
    await tester.tap(find.text('Delete account'));
    await tester.pumpAndSettle();
    expect(result, isTrue);
  });
}
