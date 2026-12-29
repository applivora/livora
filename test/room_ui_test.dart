import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:buddy/widgets/common/room_ui.dart';

void main() {
  group('RoomUi.parseDate', () {
    test('reads dd-MM-yyyy (DateHelper format)', () {
      expect(RoomUi.parseDate('31-12-2026'), DateTime(2026, 12, 31));
    });
    test('reads ISO strings, DateTime and Timestamp', () {
      expect(RoomUi.parseDate('2026-12-31'), DateTime(2026, 12, 31));
      expect(RoomUi.parseDate(DateTime(2027, 1, 5)), DateTime(2027, 1, 5));
      expect(
        RoomUi.parseDate(Timestamp.fromDate(DateTime(2027, 2, 1))),
        DateTime(2027, 2, 1),
      );
    });
    test('returns null for empty or junk', () {
      expect(RoomUi.parseDate(null), isNull);
      expect(RoomUi.parseDate(''), isNull);
      expect(RoomUi.parseDate('soon'), isNull);
    });
  });

  group('RoomUi.shortDate', () {
    test('future date shows day and month', () {
      final d = DateTime.now().add(const Duration(days: 40));
      expect(RoomUi.shortDate(d), startsWith('${d.day} '));
    });
    test('past date shows Now, missing shows a dash', () {
      expect(RoomUi.shortDate('01-01-2020'), 'Now');
      expect(RoomUi.shortDate(null), '—');
    });
  });

  test('RoomUi.openTo maps gender composition', () {
    expect(RoomUi.openTo('Male Only'), 'Men');
    expect(RoomUi.openTo('Female Only'), 'Women');
    expect(RoomUi.openTo('Women'), 'Women');
    expect(RoomUi.openTo('Mixed'), 'Mixed');
    expect(RoomUi.openTo('Any'), 'Anyone');
    expect(RoomUi.openTo(''), 'Anyone');
    expect(RoomUi.openTo(null), 'Anyone');
  });

  test('RoomUi.roomType drops the word Room', () {
    expect(RoomUi.roomType('Shared Room'), 'Shared');
    expect(RoomUi.roomType('Private room'), 'Private');
    expect(RoomUi.roomType(''), '—');
  });

  test('RoomUi.rupees uses Indian grouping', () {
    expect(RoomUi.rupees(0), '₹0');
    expect(RoomUi.rupees(500), '₹500');
    expect(RoomUi.rupees(5000), '₹5,000');
    expect(RoomUi.rupees(12500.4), '₹12,500');
    expect(RoomUi.rupees(150000), '₹1,50,000');
    expect(RoomUi.rupees(12345678), '₹1,23,45,678');
  });

  test('RoomUi.sentence lowercases following words', () {
    expect(RoomUi.sentence('Not Allowed'), 'Not allowed');
    expect(RoomUi.sentence('Prior Permission'), 'Prior permission');
    expect(RoomUi.sentence('2BHK'), '2BHK');
    expect(RoomUi.sentence('WiFi'), 'WiFi');
  });

  group('roomPhotos', () {
    const a = 'https://x.test/a.jpg', b = 'https://x.test/b.jpg';
    test('map of strings (current form)', () {
      expect(
        roomPhotos({
          'firstPhoto': a,
          'uploadedPhotos': {'Bedroom': a, 'Kitchen': b},
        }),
        [a, b],
      );
    });
    test('map of lists and plain list (older formats)', () {
      expect(
        roomPhotos({
          'uploadedPhotos': {
            'Bedroom': [a, b],
          },
        }),
        [a, b],
      );
      expect(
        roomPhotos({
          'uploadedPhotos': [b, a],
        }),
        [b, a],
      );
    });
    test('skips blanks, non-URLs and duplicates; falls back to imageUrl', () {
      expect(
        roomPhotos({
          'firstPhoto': '',
          'uploadedPhotos': {'x': 'null', 'y': 42},
          'imageUrl': a,
        }),
        [a],
      );
      expect(roomPhotos({}), isEmpty);
    });
  });
}
