import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:buddy/config/livora_tokens.dart';
import 'package:buddy/config/theme.dart';
import 'package:buddy/screens/details/flatmate_details.dart';
import 'package:buddy/screens/details/hostelpg_details.dart';
import 'package:buddy/screens/details/property_details.dart';
import 'package:buddy/screens/details/service_details.dart';
import 'package:buddy/screens/living/split_screen.dart';
import 'package:buddy/widgets/ios_tab_bar.dart';
import 'package:buddy/widgets/listing/listing_card.dart';
import 'package:buddy/widgets/livora/lv_section.dart';

/// Small phone, large text, both themes: any overflow fails the test.
void everyLook(String name, Widget Function() screen, String expected) {
  for (final dark in [true, false]) {
    testWidgets('$name, ${dark ? 'dark' : 'light'}, 2x text', (tester) async {
      tester.view.physicalSize = const Size(360, 740);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: dark ? BuddyTheme.darkTheme : BuddyTheme.lightTheme,
          builder:
              (context, child) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: const TextScaler.linear(2)),
                child: child!,
              ),
          home: screen(),
        ),
      );
      await tester.pump();
      expect(find.textContaining(expected), findsWidgets);
    });
  }
}

double contrast(Color a, Color b) {
  final x = a.computeLuminance() + .05, y = b.computeLuminance() + .05;
  return x > y ? x / y : y / x;
}

void main() {
  test('text is readable on every background, both themes', () {
    for (final t in [LivoraTokens.dark, LivoraTokens.light]) {
      for (final back in [t.bg, t.surface]) {
        for (final text in [
          t.textPrimary,
          t.textSecondary,
          t.primaryText,
          t.vibe,
          t.success,
          t.danger,
        ]) {
          expect(contrast(text, back), greaterThanOrEqualTo(4.5));
        }
      }
      expect(contrast(t.onPrimary, t.primaryFill), greaterThanOrEqualTo(4.5));
      expect(contrast(t.onVibe, t.vibe), greaterThanOrEqualTo(4.5));
    }
  });
  everyLook(
    'room preview',
    () => const PropertyDetailsScreen(
      propertyId: '',
      previewData: {
        'title': 'Private room in 2BHK, Kothrud',
        'location': 'Kothrud, Pune, Maharashtra, India',
        'rent': 12000,
        'deposit': 24000,
        'facilities': {'WiFi': true, 'Attached Washroom': true},
        'name': 'Asha',
      },
    ),
    'Private room',
  );
  everyLook(
    'PG preview',
    () => const HostelDetailsScreen(
      propertyId: '',
      previewData: {
        'title': 'Sunrise PG',
        'address': 'Kothrud',
        'startingAt': 6000,
        'roomTypes': {'2 Bed Room': true},
        'sharingPrices': {'double': 6000},
      },
    ),
    'Sunrise PG',
  );
  everyLook(
    'service preview',
    () => const ServiceDetailsScreen(
      serviceId: '',
      previewData: {
        'serviceName': 'Quick Wash',
        'serviceType': 'Laundry',
        'price': 60,
        'priceUnit': 'kg',
      },
    ),
    '₹60 per kg',
  );
  everyLook(
    'flatmate preview',
    () => const FlatmateDetailsPage(
      isPreview: true,
      flatmateData: {
        'name': 'Ravi',
        'ageGroup': '16-17',
        'budgetMin': 6000,
        'budgetMax': 9000,
        'moveIn': 'now',
        'lifestyle': ['Early Bird'],
      },
    ),
    'Right now',
  );
  everyLook(
    'cards',
    () => Scaffold(
      body: ListView(
        children: const [
          ListingCard(
            category: 'room',
            data: {'title': 'A long room title in a big flat', 'rent': 9000},
          ),
          ListingCard(
            category: 'flatmate',
            data: {'name': 'Ravi', 'budget': '8000'},
            small: true,
          ),
        ],
      ),
    ),
    'A long room',
  );
  everyLook(
    'tiles and tab bar',
    () => Scaffold(
      body: LvTileGrid(
        children: [
          LvTile(icon: Icons.apartment, title: 'PGs & Hostels', onTap: () {}),
          LvTile(icon: Icons.storefront, title: 'Services', onTap: () {}),
          LvTile(icon: Icons.cleaning_services, title: 'Cleaning', onTap: () {}),
        ],
      ),
      bottomNavigationBar: IosTabBar(
        currentIndex: 0,
        onTap: (_) {},
        onCenterAction: () {},
        items: [
          for (final label in ['Home', 'Explore', 'Flatmates', 'Living'])
            IosTabItem(
              icon: Icons.home_outlined,
              activeIcon: Icons.home,
              label: label,
            ),
        ],
      ),
    ),
    'PGs & Hostels',
  );
  everyLook('split', () => const SplitScreen(), 'Total');

  testWidgets('custom shares must match the total before sharing', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(theme: BuddyTheme.darkTheme, home: const SplitScreen()),
    );
    await tester.enterText(find.widgetWithText(TextField, 'Total'), '1000');
    await tester.pump();
    expect(find.text('₹500'), findsNWidgets(2));
    await tester.tap(find.text('Custom'));
    await tester.pump();
    await tester.enterText(
      find.widgetWithText(TextField, 'Share').first,
      '700',
    );
    await tester.pump();
    expect(find.text('₹300 left to share out'), findsOneWidget);
    await tester.tap(find.text('Add person'));
    await tester.pump();
    await tester.tap(find.byTooltip('Remove Person 3'));
    await tester.pump();
    expect(find.text('Person 3'), findsNothing);
  });
}
