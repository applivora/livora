import 'package:flutter_test/flutter_test.dart';
import 'package:buddy/models/amenities.dart';
import 'package:buddy/models/filter_criteria.dart';
import 'package:buddy/models/listing_filter.dart';
import 'package:buddy/models/listing_view.dart';
import 'package:buddy/widgets/forms/form_answers.dart';

List<(String, String)> rowsOf(ListingView v) => [
  ...v.highlights,
  for (final s in v.sections) ...s.rows,
];

void main() {
  group('what a listing shows', () {
    test('an almost empty listing invents nothing', () {
      for (final category in ['room', 'hostel', 'service', 'flatmate']) {
        final v = ListingView.of(category, {'title': 'X', 'name': 'X'});
        expect(v.price, isNull, reason: category);
        expect(rowsOf(v), isEmpty, reason: category);
        expect(v.sections, isEmpty, reason: category);
        expect(v.availability, isNull, reason: category);
      }
    });

    test('older room', () {
      final v = ListingView.of('room', {
        'rent': '9,500',
        'deposit': 0,
        'hasAttachedBathroom': false,
        'genderComposition': 'Male Only',
        'lookingFor': 'Any',
        'facilities': {'AC': true, 'WiFi': false},
        'uploadedPhotos': {'Kitchen': 'https://k', 'Bedroom': 'https://b'},
        'contact': '99',
        'sharePhoneNumber': false,
      });
      expect(v.price, '₹9,500 per month');
      expect(
        rowsOf(v),
        containsAll([
          ('Deposit', 'None'),
          ('Washroom', 'Shared'),
          ('Looking for', 'Anyone'),
          ('Current flatmates', 'Men'),
        ]),
      );
      expect(v.sections.last.chips, ['Air Conditioner']);
      expect(v.photos, ['https://b', 'https://k']);
      expect(v.phone, isEmpty);
    });

    test('PG with and without sharing prices', () {
      final old = ListingView.of('hostel', {
        'startingAt': 6000,
        'address': 'Kothrud, Pune',
        'roomTypes': {'2 Bed Room': true, '3 Bed Room': false},
      });
      expect(old.location, 'Kothrud, Pune');
      expect(old.sections.single.chips, ['Double sharing']);
      final now = ListingView.of('hostel', {
        'startingAt': 6000,
        'roomTypes': {'2 Bed Room': true, '1 Bed Room (Private)': true},
        'sharingPrices': {'double': 6000, 'single': 11000},
      });
      expect(now.sections.single.rows, [
        ('Single room', '₹11,000'),
        ('Double sharing', '₹6,000'),
      ]);
    });

    test('service prices, old and new', () {
      String? price(Map<String, dynamic> d) => servicePrice(d);
      expect(
        price({'serviceType': 'Laundry', 'price': 60, 'priceUnit': 'kg'}),
        '₹60 per kg',
      );
      expect(
        price({'serviceType': 'Mess', 'charges': '3000'}),
        '₹3,000 per month',
      );
      expect(
        price({'serviceType': 'Café', 'priceRange': '100-200'}),
        '₹100-200 per person',
      );
      expect(price({'serviceType': 'Library', 'charges': ''}), isNull);
      expect(serviceHours({'openingTime': '9:00 AM'}), isNull);
    });

    test('flatmate budget and move-in', () {
      expect(flatmateBudget({'budget': '8000'}), '₹8,000');
      expect(
        flatmateBudget({'budgetMin': 6000, 'budgetMax': 10000}),
        '₹6,000 to ₹10,000',
      );
      expect(flatmateMoveIn({'moveIn': 'this_month'}), 'This month');
      expect(
        flatmateMoveIn({'moveInDate': '2026-12-30T00:00:00'}),
        '30-12-2026',
      );
      expect(flatmateMoveIn({}), isNull);
    });
  });

  group('filters', () {
    const all = FilterCriteria();
    bool ok(String c, Map<String, dynamic> d, FilterCriteria f) =>
        matchesCriteria(c, d, f);

    test('the top of the budget slider means or more', () {
      expect(ok('room', {'rent': 80000}, all), isTrue);
      expect(
        ok('room', {'rent': 80000}, all.copyWith(maxBudget: 40000)),
        isFalse,
      );
    });

    test('ranges overlap the budget', () {
      final person = {'budgetMin': 6000, 'budgetMax': 10000};
      expect(ok('flatmate', person, all.copyWith(minBudget: 9000)), isTrue);
      expect(ok('flatmate', person, all.copyWith(minBudget: 11000)), isFalse);
    });

    test('city by name, id or alias', () {
      final pune = all.copyWith(location: 'Pune');
      expect(ok('room', {'cityId': 'pune'}, pune), isTrue);
      expect(ok('room', {'location': 'Wakad, Pimpri'}, pune), isTrue);
      expect(ok('room', {'location': 'Andheri, Mumbai'}, pune), isFalse);
    });

    test('day-first dates from older listings are understood', () {
      expect(asDate('31-12-2026'), DateTime(2026, 12, 31));
      expect(asDate('2026-12-31'), DateTime(2026, 12, 31));
      for (final junk in ['31-02-2026', 'soon', '', null]) {
        expect(asDate(junk), isNull);
      }
      expect(flatmateMoveIn({'moveInDate': '30-12-2026'}), '30-12-2026');
      final by = all.copyWith(moveInDate: DateTime(2026, 12, 1));
      expect(ok('room', {'availableFromDate': '31-12-2026'}, by), isFalse);
    });

    test('an attached bathroom counts in its older field', () {
      final bath = all.copyWith(amenities: ['Attached Washroom']);
      expect(ok('room', {'hasAttachedBathroom': true}, bath), isTrue);
      expect(ok('room', {'hasAttachedBathroom': false}, bath), isFalse);
    });

    test('an amenity stored as false does not count', () {
      final wifi = all.copyWith(amenities: ['WiFi']);
      expect(
        ok('room', {
          'facilities': {'WiFi': false},
        }, wifi),
        isFalse,
      );
      expect(
        ok('room', {
          'facilities': {'WiFi': true},
        }, wifi),
        isTrue,
      );
      expect(amenitiesOf(['CCTV']), {'CCTV Security'});
    });

    test('move-in date can be set and cleared', () {
      final by = all.copyWith(moveInDate: DateTime(2027, 1, 10));
      expect(ok('room', {'availableFromDate': '2027-02-01'}, by), isFalse);
      expect(ok('room', {'availableFromDate': '2027-01-01'}, by), isTrue);
      expect(by.copyWith(clearMoveIn: true).moveInDate, isNull);
    });

    test('type for services and sharing for PGs', () {
      final mess = all.copyWith(roomType: 'Mess');
      expect(ok('service', {'serviceType': 'Mess'}, mess), isTrue);
      expect(ok('service', {'serviceType': 'Library'}, mess), isFalse);
      final two = all.copyWith(roomType: '2 Bed Room');
      expect(
        ok('hostel', {
          'roomTypes': {'2 Bed Room': true},
        }, two),
        isTrue,
      );
      expect(two.formatSummary(), 'Double sharing');
    });

    test('every search word must appear', () {
      final d = {'title': 'Private room', 'location': 'Kothrud, Pune'};
      expect(matchesSearch(d, 'kothrud private'), isTrue);
      expect(matchesSearch(d, 'kothrud shared'), isFalse);
      expect(matchesSearch(d, ' '), isTrue);
    });

    test('nearest first, within budget', () {
      final far = {'rent': 7000, 'latitude': 18.56, 'longitude': 73.80};
      final near = {'rent': 7000, 'latitude': 18.505, 'longitude': 73.81};
      final away = {'rent': 7000, 'latitude': 19.07, 'longitude': 72.87};
      final dear = {'rent': 20000, 'latitude': 18.505, 'longitude': 73.81};
      expect(
        matchingListings(
          'room',
          [far, away, dear, near],
          lat: 18.507,
          lng: 73.807,
          budgetMax: 10000,
        ),
        [near, far],
      );
    });
  });

  group('form answers', () {
    test('survive a save and restore', () {
      final a = FormAnswers();
      a.text('rent').text = '8,000';
      a['tags'] = ['x'];
      a['opens'] = '9:30';
      final b = FormAnswers()..restore({...a.toJson(), 'step': 2});
      expect(b.amount('rent'), 8000);
      expect(b.list('tags'), ['x']);
      expect(b.time('opens')?.minute, 30);
      expect(b.number('step'), 2);
    });

    test('a cancelled payment may be retried, an uncertain one may not', () {
      expect(paymentMayHaveGoneThrough('Verification failed: x'), isTrue);
      expect(paymentMayHaveGoneThrough('Payment cancelled'), isFalse);
    });
  });
}
