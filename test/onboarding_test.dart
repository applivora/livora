import 'package:buddy/config/launch_cities.dart';
import 'package:buddy/models/onboarding_draft.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('cityIdFor', () {
    test('matches names and aliases', () {
      expect(
        cityIdFor('Indiranagar, Bangalore, India', null, null),
        'bengaluru',
      );
      expect(cityIdFor('Sector 29, Gurgaon', null, null), 'delhi_ncr');
      expect(cityIdFor('Vashi, Navi Mumbai', null, null), 'mumbai');
    });

    test('prefers the city over a road named after another city', () {
      expect(
        cityIdFor('Old Mumbai Highway, Hyderabad, India', null, null),
        'hyderabad',
      );
    });

    test('falls back to the nearest centre within 60 km', () {
      expect(cityIdFor('Somewhere', 18.60, 73.75), 'pune');
      expect(cityIdFor('Jaipur', 26.91, 75.79), otherCityId);
      expect(cityIdFor(null, null, null), otherCityId);
    });
  });

  test('draft survives saving and only writes answered fields', () {
    final draft = OnboardingDraft(
      goal: 'room',
      areaLabel: 'Kothrud, Pune',
      cityId: 'pune',
      budgetMin: 6000,
      budgetMax: 10000,
      moveIn: 'this_month',
    );
    final copy = OnboardingDraft.fromJson(draft.toJson());
    expect(copy.summary('Pune'), 'Room near Kothrud, ₹6–10k, this month');
    expect(OnboardingDraft(goal: 'room').toPrefs(), {'goal': 'room'});
  });
}
