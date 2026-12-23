import 'package:buddy/models/vibe_questions.dart';
import 'package:buddy/services/vibe_match_service.dart';
import 'package:flutter_test/flutter_test.dart';

/// Answers in table order.
VibeProfile p(List<int> values, [List<String> dealbreakers = const []]) =>
    VibeProfile(
      answers: {
        for (var i = 0; i < values.length; i++) vibeQuestions[i].key: values[i],
      },
      dealbreakers: dealbreakers,
    );

List<int> ones([Map<String, int> changes = const {}]) => [
  for (final q in vibeQuestions) changes[q.key] ?? 1,
];

void main() {
  test('scoring table', () {
    expect(vibeScore(p(ones()), p(ones())), 100);
    expect(vibeScore(p(List.filled(10, 0)), p(List.filled(10, 3))), 0);
    expect(vibeScore(p(ones()), p([2, 1, 1, 2, 1, 0, 1, 1, 3, 1])), 84);
    expect(vibeScore(p(ones()), p(ones({'smoke': 3}))), 90);
    expect(vibeScore(p(ones(), ['smoke']), p(ones({'smoke': 3}))), 49);
    expect(vibeScore(p(ones()), p(ones({'smoke': 3}), ['smoke'])), 49);
    expect(vibeScore(p(ones(), ['clean']), p(ones({'clean': 2}))), 92);
    expect(vibeScore(p(ones()), p(List.filled(5, 1))), isNull);
    expect(vibeScore(p(ones()), p(List.filled(6, 1))), 100);
  });

  test('score is the same from both sides', () {
    final a = p([0, 1, 2, 3, 0, 1, 2, 3, 0, 1], ['sleep']);
    final b = p([3, 3, 1, 1, 0, 2, 2, 0, 1, 1], ['guests']);
    expect(vibeScore(a, b), vibeScore(b, a));
  });

  test('labels', () {
    expect(vibeLabel(85), contains('Same wavelength'));
    expect(vibeLabel(70), contains('Great fit'));
    expect(vibeLabel(50), contains('Could work'));
    expect(vibeLabel(49), contains('Different vibes'));
  });

  test('reasons name agreements and the biggest difference', () {
    final reasons = vibeReasons(
      p(ones({'sleep': 3, 'clean': 0, 'guests': 0})),
      p(ones({'sleep': 3, 'clean': 0, 'guests': 3})),
    );
    expect(reasons, [
      'You both sleep late',
      'You both keep it tidy',
      'Talk about: guests',
    ]);
  });

  test('bad stored data is ignored', () {
    final profile = VibeProfile.fromMap({
      'answers': {'sleep': 9, 'clean': '1', 'guests': 2, 'religion': 1},
    });
    expect(profile.answers, {'guests': 2});
  });
}
