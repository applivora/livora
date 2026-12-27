import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:buddy/config/theme.dart';
import 'package:buddy/models/filter_criteria.dart';
import 'package:buddy/models/listing_view.dart';
import 'package:buddy/screens/details/property_details.dart';
import 'package:buddy/widgets/listing/listing_browser.dart';
import 'package:buddy/widgets/listing/listing_card.dart';
import 'package:buddy/widgets/livora/lv_section.dart';

final now = DateTime(2026, 12, 25, 12);

const room = {
  'title': 'Sunny room',
  'rent': 9000,
  'location': 'Kothrud, Pune',
  'roomType': 'Shared Room',
  'flatSize': '2BHK',
  'lookingFor': 'Male',
  'availableFromDate': '2026-12-31',
  'currentFlatmates': 1,
  'maxFlatmates': 3,
};
const pg = {
  'title': 'Sunrise PG',
  'hostelFor': 'Female',
  'startingAt': 6000,
  'sharingPrices': {'single': 11000, 'triple': 6000},
  'foodType': 'Not Provided',
};
const service = {
  'serviceName': 'Annapurna',
  'serviceType': 'Mess',
  'price': 3200,
  'openingTime': '8:00 AM',
  'closingTime': '9:00 PM',
  'offDay': 'Sunday',
  'foodType': 'Veg',
  'hasHomeDelivery': true,
};
const person = {
  'name': 'Riya',
  'age': 24,
  'budgetMin': 8000,
  'moveIn': 'now',
  'preferredFlatmateGender': 'Female Only',
};

Widget page(String category, List<Map<String, dynamic>> sample) => MaterialApp(
  theme: BuddyTheme.darkTheme,
  home: Scaffold(
    body: ListingBrowser(
      category: category,
      title: 'Listings',
      hint: 'Search',
      search: TextEditingController(),
      criteria: ValueNotifier(FilterCriteria.empty),
      sample: sample,
    ),
  ),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setupFirebaseCoreMocks();
  setUpAll(Firebase.initializeApp);

  test('every kind of card has four facts, blank when unknown', () {
    expect(factsOf('room', room, now: now), [
      ('Room', 'Shared'),
      ('Flat', '2BHK'),
      ('Open to', 'Men'),
      ('Available from', '31 Dec'),
    ]);
    expect(factsOf('hostel', pg, now: now), [
      ('For', 'Women'),
      ('Sharing', '1, 3'),
      ('Meals', 'No'),
      ('Available from', ''),
    ]);
    expect(factsOf('service', service, now: now), [
      ('Opens', '8:00 AM'),
      ('Closes', '9:00 PM'),
      ('Weekly off', 'Sunday'),
      ('Food', 'Veg'),
    ]);
    for (final c in ['room', 'hostel', 'flatmate']) {
      expect(factsOf(c, const {}, now: now), hasLength(4), reason: c);
    }
  });

  test('a business says what it is and when it is open', () {
    expect(businessLine('hostel', {...pg, 'hostelType': 'PG'}), 'PG for women');
    expect(businessLine('hostel', const {}), '');
    expect(businessLine('service', service), 'Mess');
    final week = weekHours(service)!;
    expect(week.first, '8:00 AM to 9:00 PM');
    expect(week.last, isNull);
    // Without a weekly off the week is not guessed
    expect(weekHours({...service, 'offDay': null}), isNull);
    expect(weekHours({...service, 'offDay': 'None'}), everyElement(isNotNull));
  });

  testWidgets('quick filters narrow PGs and switch off again', (tester) async {
    tester.view.physicalSize = const Size(400, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      page('hostel', [
        pg,
        {...pg, 'title': 'Boys PG', 'hostelFor': 'Male'},
      ]),
    );
    await tester.pump();
    expect(find.text('2 PGs'), findsOneWidget);
    await tester.tap(find.widgetWithText(ChoiceChip, 'For women'));
    await tester.pumpAndSettle();
    expect(find.text('1 PG'), findsOneWidget);
    expect(find.text('Boys PG'), findsNothing);
    await tester.tap(find.widgetWithText(ChoiceChip, 'For women'));
    await tester.pumpAndSettle();
    expect(find.text('2 PGs'), findsOneWidget);
  });

  test('spots open only when the listing really says so', () {
    expect(spotsOf(room), (living: 1, most: 3));
    expect(spotsOf({'currentFlatmates': 1}), isNull);
    expect(spotsOf({'currentFlatmates': 4, 'maxFlatmates': 3}), isNull);
  });

  test('sorting puts unknown prices and dates last', () {
    final list = [
      {'title': 'none'},
      {'title': 'high', 'rent': 9000, 'availableFromDate': '2027-02-01'},
      {'title': 'low', 'rent': 4000, 'availableFromDate': '2027-01-01'},
    ];
    List<Object?> by(String sort) => [
      for (final d in [...list]..sort(sortBy('room', sort, now))) d['title'],
    ];
    expect(by('low'), ['low', 'high', 'none']);
    expect(by('high'), ['high', 'low', 'none']);
    expect(by('soon'), ['low', 'high', 'none']);
    expect(sortBy('room', 'rec', now), isNull);
  });

  testWidgets('segments report the one tapped', (tester) async {
    String? picked;
    await tester.pumpWidget(
      MaterialApp(
        theme: BuddyTheme.lightTheme,
        home: Scaffold(
          body: LvSegments(
            options: const {'room': 'Rooms', 'hostel': 'PGs'},
            selected: 'room',
            onChanged: (v) => picked = v,
          ),
        ),
      ),
    );
    await tester.tap(find.text('PGs'));
    expect(picked, 'hostel');
  });

  testWidgets('the sort menu reorders the cards', (tester) async {
    tester.view.physicalSize = const Size(400, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      page('room', [
        {...room, 'title': 'Dear', 'rent': 9000},
        {...room, 'title': 'Cheap', 'rent': 4000},
      ]),
    );
    await tester.pump();
    double top(String s) => tester.getTopLeft(find.text(s)).dy;
    expect(find.text('2 rooms'), findsOneWidget);
    expect(top('Dear'), lessThan(top('Cheap')));
    await tester.tap(find.text('Recommended'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Price: low to high').last);
    await tester.pumpAndSettle();
    expect(top('Cheap'), lessThan(top('Dear')));
  });

  for (final (category, data) in [
    ('room', room),
    ('hostel', pg),
    ('service', service),
    ('flatmate', person),
  ]) {
    testWidgets('$category card fits a small phone at 2x text', (tester) async {
      tester.view.physicalSize = const Size(320, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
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
          home: Scaffold(
            body: SingleChildScrollView(
              child: ListingCard(category: category, data: data),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.byType(ListingCard), findsOneWidget);
    });
  }

  testWidgets('detail rows end at the right edge of the card', (tester) async {
    tester.view.physicalSize = const Size(400, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: BuddyTheme.darkTheme,
        home: const PropertyDetailsScreen(
          propertyId: '',
          previewData: {...room, 'deposit': 18000},
        ),
      ),
    );
    await tester.pump();
    expect(
      tester.getTopRight(find.text('₹18,000')).dx,
      tester.getTopRight(find.text('₹9,000')).dx,
    );
    expect(tester.getTopRight(find.text('₹18,000')).dx, 368);
  });
}
