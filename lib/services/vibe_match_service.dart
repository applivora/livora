import 'package:buddy/models/vibe_questions.dart';

/// Scoring for Vibe Match. No Firebase imports, so it can be unit tested.
class VibeProfile {
  final Map<String, int> answers;
  final List<String> dealbreakers;

  const VibeProfile({required this.answers, this.dealbreakers = const []});

  /// Ignores unknown keys and out-of-range values.
  factory VibeProfile.fromMap(Map<String, dynamic> data) {
    final raw = data['answers'];
    return VibeProfile(
      answers: {
        if (raw is Map)
          for (final q in vibeQuestions)
            if (raw[q.key] case final int v when v >= 0 && v <= 3) q.key: v,
      },
      dealbreakers: [
        for (final k in (data['dealbreakers'] as List?) ?? const []) '$k',
      ],
    );
  }
}

const minCommonAnswers = 6;

/// 0 to 100, or null when fewer than [minCommonAnswers] questions overlap.
/// The same whichever person is viewing.
int? vibeScore(VibeProfile a, VibeProfile b) {
  final dealbreakers = {...a.dealbreakers, ...b.dealbreakers};
  var common = 0;
  var total = 0.0;
  var matched = 0.0;
  var broken = false;
  for (final q in vibeQuestions) {
    final x = a.answers[q.key];
    final y = b.answers[q.key];
    if (x == null || y == null) continue;
    common++;
    final sim = 1 - (x - y).abs() / 3;
    final isDealbreaker = dealbreakers.contains(q.key);
    final weight = q.weight * (isDealbreaker ? 2 : 1);
    total += weight;
    matched += weight * sim;
    if (isDealbreaker && sim < 0.5) broken = true;
  }
  if (common < minCommonAnswers) return null;
  final score = (100 * matched / total).round();
  return broken && score > 49 ? 49 : score;
}

String vibeLabel(int score) {
  if (score >= 85) return '✨ Same wavelength';
  if (score >= 70) return '😄 Great fit';
  if (score >= 50) return '🙂 Could work';
  return '🤔 Different vibes';
}

/// Two strongest agreements, then the biggest difference.
List<String> vibeReasons(VibeProfile a, VibeProfile b) {
  final shared = [
    for (final q in vibeQuestions)
      if (a.answers[q.key] != null && b.answers[q.key] != null)
        (q: q, x: a.answers[q.key]!, y: b.answers[q.key]!),
  ];
  final agreements =
      shared.where((s) => (s.x - s.y).abs() <= 1).toList()..sort((l, r) {
        final gap = (l.x - l.y).abs().compareTo((r.x - r.y).abs());
        return gap != 0 ? gap : r.q.weight.compareTo(l.q.weight);
      });
  final differences =
      shared.where((s) => (s.x - s.y).abs() >= 2).toList()..sort((l, r) {
        final gap = (r.x - r.y).abs().compareTo((l.x - l.y).abs());
        return gap != 0 ? gap : r.q.weight.compareTo(l.q.weight);
      });
  return [
    for (final s in agreements.take(2))
      s.x + s.y <= 2 ? s.q.bothLow : s.q.bothHigh,
    if (differences.isNotEmpty) 'Talk about: ${differences.first.q.topic}',
  ];
}

/// Names matching the lifestyle filter, saved as `tags`.
List<String> vibeFilterTags(Map<String, int> answers) {
  bool low(String k) => (answers[k] ?? 9) <= 1;
  return [
    if (low('sleep')) 'Early Bird',
    if (answers['sleep'] == 3) 'Night Owl',
    if (low('smoke')) 'Non-Smoker',
    if (low('kitchen')) 'Vegetarian',
    if (low('clean')) 'Clean & Tidy',
    if (answers['guests'] == 3) 'Party Friendly',
  ];
}

/// Up to three playful titles from the clearest answers.
List<String> vibeTitles(Map<String, int> answers) {
  const titles = <String, List<String>>{
    'sleep': [
      '😴 Early Sleeper',
      '🌙 Calm Evenings',
      '🎬 Binge Watcher',
      '🦉 Night Owl',
    ],
    'clean': [
      '✨ Neat Freak',
      '🧽 Tidy Soul',
      '📅 Relaxed Cleaner',
      '🏔️ Sink Sculptor',
    ],
    'guests': [
      '🚪 Peace Lover',
      '📱 Heads-up Host',
      '🍕 Weekend Host',
      '🎉 Open Door',
    ],
    'social': [
      '👋 Friendly Neighbour',
      '☕ Chai Buddy',
      '🍿 Movie Buff',
      '👯 Flat Family',
    ],
    'noise': [
      '🤫 Quiet Zone',
      '🎧 Headphones On',
      '🎶 Background Tunes',
      '🔊 Speakers Up',
    ],
  };
  final picked = [
    for (final e in titles.entries)
      if (answers[e.key] == 0 || answers[e.key] == 3) e.value[answers[e.key]!],
    for (final e in titles.entries)
      if (answers[e.key] == 1 || answers[e.key] == 2) e.value[answers[e.key]!],
  ];
  return picked.take(3).toList();
}
