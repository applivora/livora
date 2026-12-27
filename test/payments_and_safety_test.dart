import 'package:buddy/config/age.dart';
import 'package:buddy/config/theme.dart';
import 'package:buddy/models/listing_status.dart';
import 'package:buddy/services/listing_plans.dart';
import 'package:buddy/widgets/forms/form_answers.dart';
import 'package:buddy/widgets/phone_code_sheet.dart';
import 'package:buddy/widgets/relist_sheet.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> show(WidgetTester tester, Widget child) async {
  await tester.pumpWidget(
    MaterialApp(theme: BuddyTheme.lightTheme, home: Scaffold(body: child)),
  );
  await tester.pumpAndSettle();
}

void main() {
  test('a listing shows the state the server gave it', () {
    expect(listingStatusLabel({'visibility': true, 'status': 'active'}), 'Active');
    expect(listingStatusLabel({'visibility': false, 'status': 'expired'}), 'Expired');
    expect(
      listingStatusLabel({'visibility': false, 'status': 'payment_pending'}),
      'Payment pending',
    );
    expect(
      listingStatusLabel({'visibility': false, 'status': 'active', 'hidden': true}),
      'Hidden by our team',
    );
    expect(relistLabel({'visibility': false, 'status': 'draft'}), 'Pay and post');
    expect(relistLabel({'visibility': false, 'status': 'expired'}), 'Relist');
  });

  test('every listing type has a price list', () {
    expect(ListingPlans.serviceFor.keys, {'room', 'flatmate', 'hostel', 'service'});
  });

  test('messages about a taken payment never invite a second one', () {
    expect(
      paymentMayHaveGoneThrough(
        'Payment received. Our team needs to check it before activating.',
      ),
      isTrue,
    );
    expect(paymentMayHaveGoneThrough('Payment cancelled'), isFalse);
  });

  test('adults only', () => expect(kMinimumAge, 18));

  testWidgets('relisting always shows a price and returns the plan', (
    tester,
  ) async {
    String? plan;
    await tester.pumpWidget(
      MaterialApp(
        theme: BuddyTheme.lightTheme,
        home: Builder(
          builder:
              (context) => TextButton(
                onPressed: () async {
                  plan = await showModalBottomSheet<String>(
                    context: context,
                    isScrollControlled: true,
                    builder:
                        (_) => RelistSheet(
                          isLive: false,
                          loadPlans:
                              () async => const {
                                '7Day': PlanPrice(149, 99),
                                '1Month': PlanPrice(399),
                                '1Day': PlanPrice(0), // Not configured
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
    expect(find.text('Pay ₹99'), findsOneWidget);
    expect(find.text('1Day'), findsNothing);
    await tester.tap(find.text('1Month'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pay ₹399'));
    await tester.pumpAndSettle();
    expect(plan, '1Month');
  });

  testWidgets('a wrong phone code can be tried again', (tester) async {
    await show(
      tester,
      PhoneCodeSheet(
        request: (phone) async {
          expect(phone, '+919876543210');
          return 'id';
        },
        verify:
            (id, code) async =>
                throw FirebaseAuthException(code: 'credential-already-in-use'),
      ),
    );
    await tester.enterText(find.byType(TextField), '9876543210');
    await tester.pump();
    await tester.tap(find.text('Send code'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '123456');
    await tester.pump();
    await tester.tap(find.text('Verify'));
    await tester.pumpAndSettle();
    expect(
      find.text('Another Livora account already uses this number.'),
      findsOneWidget,
    );
  });
}
