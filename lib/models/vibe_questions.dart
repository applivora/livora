class VibeOption {
  final String emoji;
  final String label;
  const VibeOption(this.emoji, this.label);
}

class VibeQuestion {
  final String key;
  final int weight;

  /// Short name used in deal-breakers and "Talk about".
  final String topic;
  final String question;

  /// Ordered along a scale. Do not reorder: scores depend on the distance.
  final List<VibeOption> options;

  /// Shared-trait phrases for the low and high end of the scale.
  final String bothLow;
  final String bothHigh;

  const VibeQuestion({
    required this.key,
    required this.weight,
    required this.topic,
    required this.question,
    required this.options,
    required this.bothLow,
    required this.bothHigh,
  });
}

const vibeQuestions = <VibeQuestion>[
  VibeQuestion(
    key: 'sleep',
    weight: 3,
    topic: 'sleep',
    question: "It's 11:30 pm. You are…",
    options: [
      VibeOption('😴', 'Asleep already'),
      VibeOption('🥱', 'Winding down'),
      VibeOption('🎬', 'One more episode'),
      VibeOption('🦉', 'Just getting started'),
    ],
    bothLow: 'You both sleep early',
    bothHigh: 'You both sleep late',
  ),
  VibeQuestion(
    key: 'clean',
    weight: 3,
    topic: 'cleaning',
    question: 'Dishes in the sink?',
    options: [
      VibeOption('✨', 'Washed right away'),
      VibeOption('🧽', 'Before bed'),
      VibeOption('📅', 'Tomorrow, promise'),
      VibeOption('🏔️', "It's a sculpture now"),
    ],
    bothLow: 'You both keep it tidy',
    bothHigh: 'You are both relaxed about dishes',
  ),
  VibeQuestion(
    key: 'guests',
    weight: 2,
    topic: 'guests',
    question: 'Friends coming over?',
    options: [
      VibeOption('🚪', 'Rarely, I like my peace'),
      VibeOption('📱', 'Tell me first'),
      VibeOption('🍕', 'Weekends are fine'),
      VibeOption('🎉', "Door's always open"),
    ],
    bothLow: 'You both like a quiet home',
    bothHigh: 'You both enjoy having people over',
  ),
  VibeQuestion(
    key: 'noise',
    weight: 2,
    topic: 'noise',
    question: 'The perfect flat sounds like…',
    options: [
      VibeOption('🤫', 'A library'),
      VibeOption('🎧', 'Headphones on'),
      VibeOption('🎶', 'Music in the background'),
      VibeOption('🔊', 'Speakers up'),
    ],
    bothLow: 'You both like it quiet',
    bothHigh: 'You both like some noise',
  ),
  VibeQuestion(
    key: 'kitchen',
    weight: 2,
    topic: 'the kitchen',
    question: 'Kitchen rules?',
    options: [
      VibeOption('🥦', 'Pure veg kitchen, please'),
      VibeOption('🌱', "I'm veg, you do you"),
      VibeOption('🍳', 'I eat everything, sometimes'),
      VibeOption('🍗', 'Non-veg is daily life'),
    ],
    bothLow: 'You are both veg at home',
    bothHigh: 'You are both easy about food',
  ),
  VibeQuestion(
    key: 'smoke',
    weight: 3,
    topic: 'smoking',
    question: 'Smoking at home?',
    options: [
      VibeOption('🚭', 'Not around me'),
      VibeOption('🌬️', 'Balcony is OK'),
      VibeOption('🚬', 'I smoke, only outside'),
      VibeOption('💨', 'I smoke at home'),
    ],
    bothLow: 'You both keep smoke out',
    bothHigh: 'You are both fine with smoking',
  ),
  VibeQuestion(
    key: 'drink',
    weight: 2,
    topic: 'drinks at home',
    question: 'Friday night drinks at home?',
    options: [
      VibeOption('🙅', 'Not at home'),
      VibeOption('🥤', "You can, I won't"),
      VibeOption('🍻', 'Now and then'),
      VibeOption('🥂', "That's the plan"),
    ],
    bothLow: 'You both keep drinks low at home',
    bothHigh: 'You are both fine with drinks at home',
  ),
  VibeQuestion(
    key: 'bills',
    weight: 2,
    topic: 'splitting bills',
    question: 'Splitting expenses?',
    options: [
      VibeOption('🧾', 'To the last rupee'),
      VibeOption('📊', 'Settle weekly'),
      VibeOption('🗓️', 'Settle monthly'),
      VibeOption('🤷', 'It evens out'),
    ],
    bothLow: 'You both settle bills promptly',
    bothHigh: 'You are both relaxed about bills',
  ),
  VibeQuestion(
    key: 'social',
    weight: 1,
    topic: 'hanging out',
    question: 'Flatmates should be…',
    options: [
      VibeOption('👋', 'Polite neighbours'),
      VibeOption('☕', 'Chai-break friends'),
      VibeOption('🍿', 'Movie-night crew'),
      VibeOption('👯', 'Practically family'),
    ],
    bothLow: 'You both value your space',
    bothHigh: 'You both like hanging out',
  ),
  VibeQuestion(
    key: 'conflict',
    weight: 1,
    topic: 'handling problems',
    question: "Something's bugging you. You…",
    options: [
      VibeOption('💬', 'Say it right away'),
      VibeOption('🕰️', 'Wait for a good moment'),
      VibeOption('📝', 'Drop a text'),
      VibeOption('🙈', 'Hope it goes away'),
    ],
    bothLow: 'You both talk things out early',
    bothHigh: 'You both let small things slide',
  ),
];
