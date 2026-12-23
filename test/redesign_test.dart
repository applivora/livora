import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:buddy/config/category_style.dart';
import 'package:buddy/config/livora_tokens.dart';
import 'package:buddy/config/theme.dart';
import 'package:buddy/models/brand_banner.dart';
import 'package:buddy/models/house.dart';
import 'package:buddy/models/listing_view.dart';
import 'package:buddy/screens/details/hostelpg_details.dart';
import 'package:buddy/screens/home/sections/home_header.dart';
import 'package:buddy/screens/living/house_sheets.dart';
import 'package:buddy/screens/living/receipt_screen.dart';
import 'package:buddy/widgets/brand_banners.dart';
import 'package:buddy/widgets/common/listing_bottom_action_bar.dart';
import 'package:buddy/widgets/listing/listing_card.dart';
import 'package:buddy/widgets/living/house_cards.dart';
import 'package:buddy/widgets/livora/lv_section.dart';

import 'screens_test.dart' show contrast, everyLook;

Widget app(Widget body, {bool dark = false}) => MaterialApp(
  theme: dark ? BuddyTheme.darkTheme : BuddyTheme.lightTheme,
  home: Scaffold(body: body),
);

void main() {
  testWidgets('category colours are readable in both themes', (tester) async {
    for (final dark in [true, false]) {
      await tester.pumpWidget(app(const SizedBox(), dark: dark));
      await tester.pumpAndSettle();
      final context = tester.element(find.byType(Scaffold));
      final t = context.tokens;
      for (final c in ['room', 'hostel', 'service', 'flatmate']) {
        final style = CategoryStyle.of(c);
        for (final back in [t.bg, t.surface]) {
          final tinted = Color.alphaBlend(style.tint(context), back);
          expect(
            contrast(style.accent(context), tinted),
            greaterThanOrEqualTo(4.5),
            reason: '$c dark=$dark',
          );
        }
        expect(contrast(t.onPrimary, style.fill), greaterThanOrEqualTo(4.5));
      }
    }
  });

  testWidgets('cards line up when a listing leaves things out', (tester) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      app(
        const LvRail(
          children: [
            ListingCard(
              small: true,
              category: 'room',
              data: {
                'title': 'A very long room title that cannot fit on one line',
                'location': 'Kothrud, Pune',
                'rent': 9000,
                'roomType': 'Private Room',
              },
            ),
            ListingCard(small: true, category: 'room', data: {'title': 'B'}),
            ListingCard(
              small: true,
              category: 'hostel',
              data: {'title': 'C', 'startingAt': 5000},
            ),
          ],
        ),
      ),
    );
    final cards = find.byType(ListingCard);
    final heights = {
      for (var i = 0; i < 3; i++) tester.getSize(cards.at(i)).height,
    };
    expect(heights, hasLength(1));
    expect(
      tester.getTopLeft(find.text('B')).dy,
      tester.getTopLeft(find.text('C')).dy,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('messages and profile share a line and a size', (tester) async {
    await tester.pumpWidget(
      app(
        HomeHeader(
          name: 'Asha',
          photo: '',
          place: 'Kothrud',
          onPlace: () {},
          onMessages: () {},
          onProfile: () {},
        ),
      ),
    );
    final messages = tester.getRect(find.byIcon(Icons.chat_bubble_outline));
    final avatar = tester.getRect(find.byType(ClipOval));
    expect(messages.center.dy, avatar.center.dy);
    expect(avatar.height, LvRoundButton.size);
  });

  test('opening hours', () {
    final wed = DateTime(2026, 12, 23, 14, 30);
    bool? open(String a, String b, {String? off, DateTime? at}) =>
        openStatus({
          'openingTime': a,
          'closingTime': b,
          'offDay': off,
        }, at ?? wed)?.open;
    expect(open('9:00 AM', '9:00 PM'), isTrue);
    expect(open('9:00\u202fAM', '2:00\u202fPM'), isFalse);
    expect(open('09:00', '21:00'), isTrue);
    expect(open('6:00 PM', '2:00 AM'), isFalse);
    expect(open('6:00 PM', '2:00 AM', at: DateTime(2026, 12, 23, 1)), isTrue);
    expect(open('12:00 PM', '3:00 PM'), isTrue);
    expect(open('9:00 AM', '9:00 PM', off: 'Wednesday'), isFalse);
    expect(open('', ''), isNull);
    expect(open('morning', 'night'), isNull);
  });

  test('banners show only when live, and only open https', () {
    final now = DateTime(2026, 12, 24);
    BrandBanner of(Map<String, dynamic> d) =>
        BrandBanner.fromMap('a', {'title': 'T', ...d});
    expect(of({}).isLive(now), isTrue); // Banners made before this version
    expect(of({'active': false}).isLive(now), isFalse);
    expect(of({'endsAt': DateTime(2026, 12, 23)}).isLive(now), isFalse);
    expect(of({'startsAt': DateTime(2026, 12, 25)}).isLive(now), isFalse);
    expect(of({'link': 'https://example.com'}).link, isNotNull);
    expect(of({'link': 'http://example.com'}).link, isNull);
    expect(of({'link': 'javascript:alert(1)'}).link, isNull);
  });

  testWidgets('banner moves on by itself, not with reduced motion', (
    tester,
  ) async {
    final shown = <String>[];
    Widget carousel(bool still) => MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: still),
        child: Scaffold(
          body: BrandBannerCarousel(
            key: ValueKey(still),
            banners: const [
              BrandBanner(id: '1', title: 'One', sponsor: 'Acme'),
              BrandBanner(id: '2', title: 'Two'),
            ],
            onShown: (b) => shown.add(b.id),
            onTap: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpWidget(carousel(false));
    expect(find.text('Sponsored · Acme'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(shown, ['1', '2']);
    expect(find.textContaining('Sponsored'), findsNothing);
    shown.clear();
    await tester.pumpWidget(carousel(true));
    await tester.pump(const Duration(seconds: 11));
    expect(shown, ['1']);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a PG starts on its cheapest room and lets you choose', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: BuddyTheme.lightTheme,
        home: const HostelDetailsScreen(
          propertyId: '',
          previewData: {
            'title': 'PG',
            'startingAt': 6000,
            'sharingPrices': {'single': 11000, 'double': 6000},
          },
        ),
      ),
    );
    bool chosen(String label) =>
        find
            .descendant(
              of:
                  find
                      .ancestor(
                        of: find.text(label),
                        matching: find.byType(Row),
                      )
                      .first,
              matching: find.byIcon(Icons.radio_button_checked),
            )
            .evaluate()
            .isNotEmpty;
    expect(chosen('Double sharing'), isTrue);
    await tester.ensureVisible(find.text('Single room'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Single room'));
    await tester.pump();
    expect(chosen('Single room'), isTrue);
    expect(chosen('Double sharing'), isFalse);
  });

  const house = House(
    id: 'ABCD2345',
    name: 'Flat 302',
    memberIds: ['a', 'b'],
    names: {'a': 'Asha', 'b': 'Bhavna'},
    rentAmount: 30000,
    rentDay: 5,
  );
  everyLook(
    'home sections',
    () => Scaffold(
      body: ListView(
        children: [
          HomeHeader(
            name: 'Asha',
            photo: '',
            place: 'A long area name, Pune',
            onPlace: () {},
            onMessages: () {},
            onProfile: () {},
          ),
          LvIconRow([
            for (final c in ['room', 'hostel', 'flatmate', 'service'])
              (
                icon: CategoryStyle.of(c).icon,
                label: CategoryStyle.of(c).label,
                color: CategoryStyle.of(c).fill,
                onTap: () {},
              ),
          ]),
          const LvRail(
            children: [
              ListingCard(
                small: true,
                category: 'hostel',
                data: {'title': 'PG', 'startingAt': 6000},
              ),
            ],
          ),
        ],
      ),
      bottomNavigationBar: const ListingBottomActionBar(
        category: 'hostel',
        otherUserId: 'x',
        price: 'From ₹1,20,000 per month',
        priceNote: '4 or more sharing',
        phone: '1',
      ),
    ),
    'PGs & Hostels',
  );
  everyLook(
    'shared home',
    () => Scaffold(
      body: SingleChildScrollView(
        child: Column(
          children: [
            HouseHeader(
              house: house,
              me: 'a',
              onInvite: () {},
              onEdit: () {},
              onLeave: () {},
            ),
            RentCard(
              house: house,
              me: 'a',
              now: DateTime(2027, 1, 2),
              onSetUp: () {},
              onPaid: (_, __) {},
            ),
            MoneyCard(
              house: house,
              me: 'a',
              expenses: const [
                Expense(
                  what: 'Power',
                  amount: 120000,
                  paidBy: 'b',
                  split: ['a', 'b'],
                ),
              ],
              onAdd: () async {},
              onSettle: (_) {},
            ),
            ChoresCard(
              house: house,
              me: 'a',
              chores: const [Chore(title: 'Take out the trash')],
              onAdd: () async {},
              onDone: (_) {},
              onDelete: (_) {},
            ),
            HouseInvite(onCreate: () async {}, onJoin: () async {}),
          ],
        ),
      ),
    ),
    'You owe',
  );
  everyLook(
    'bill form',
    () => const Scaffold(body: BillSheet(house: house, me: 'a')),
    'Who paid?',
  );
  everyLook('receipt', () => const ReceiptScreen(tenant: 'Asha'), 'Your name');
}
