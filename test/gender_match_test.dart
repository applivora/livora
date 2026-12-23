import 'package:buddy/utils/gender_match.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a male filter never returns female-only listings', () {
    expect(matchesGenderFilter('Male', 'Female'), isFalse);
    expect(matchesGenderFilter('Male', 'Female Only'), isFalse);
  });

  test('men and women filters include listings open to anyone', () {
    for (final wanted in ['Male', 'Female']) {
      expect(matchesGenderFilter(wanted, 'Mixed'), isTrue);
      expect(matchesGenderFilter(wanted, 'Any'), isTrue);
    }
    expect(matchesGenderFilter('Female', 'Female Only'), isTrue);
  });

  test('mixed returns only open listings, All returns everything', () {
    expect(matchesGenderFilter('Mixed', 'Male Only'), isFalse);
    expect(matchesGenderFilter('Mixed', 'Mixed'), isTrue);
    expect(matchesGenderFilter('All', 'Female Only'), isTrue);
    expect(matchesGenderFilter(null, null), isTrue);
  });
}
