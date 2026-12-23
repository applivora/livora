import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:buddy/config/theme.dart';
import 'package:buddy/widgets/email_code_sheet.dart';

void main() {
  testWidgets('phone account adds an email, retries a wrong code, verifies', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    String? asked;
    bool? result;
    await tester.pumpWidget(
      MaterialApp(
        theme: BuddyTheme.lightTheme,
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
                  result = await showModalBottomSheet<bool>(
                    context: context,
                    isScrollControlled: true,
                    builder:
                        (_) => EmailCodeSheet(
                          accountEmail: '',
                          request: (email) async {
                            asked = email;
                            return false;
                          },
                          verify: (code) async {
                            if (code != '123456') {
                              throw FirebaseFunctionsException(
                                code: 'failed-precondition',
                                message: 'That code is not right.',
                              );
                            }
                          },
                          sendLink: (_) async {},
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
    await tester.enterText(find.byKey(const ValueKey('email')), 'a@b.in ');
    await tester.pump();
    await tester.ensureVisible(find.text('Send code'));
    await tester.tap(find.text('Send code'));
    await tester.pump();
    await tester.pump();
    expect(asked, 'a@b.in');
    expect(find.text('Send again in 60 s'), findsOneWidget);

    Future<void> enter(String code) async {
      await tester.enterText(find.byKey(const ValueKey('code')), code);
      await tester.pump();
      await tester.ensureVisible(find.text('Verify'));
      await tester.tap(find.text('Verify'));
      await tester.pump();
      await tester.pump();
    }

    await enter('000000');
    expect(find.text('That code is not right.'), findsOneWidget);
    await enter('123456');
    await tester.pumpAndSettle();
    expect(result, isTrue);
  });
}
