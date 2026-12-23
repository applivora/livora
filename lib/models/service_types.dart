/// `serviceType` values. The first four predate this list; do not rename them.
class ServiceKind {
  final String value;
  final String emoji;
  final String label;

  /// Boolean fields offered as chips, with their labels.
  final Map<String, String> extras;

  const ServiceKind(
    this.value,
    this.emoji,
    this.label, [
    this.extras = const {},
  ]);
}

const serviceKinds = [
  ServiceKind('Mess', '🍱', 'Mess or tiffin', {'hasHomeDelivery': 'Delivers'}),
  ServiceKind('Laundry', '🧺', 'Laundry'),
  ServiceKind('Cleaning', '🧹', 'Cleaning or help'),
  ServiceKind('Library', '📚', 'Library', {
    'ac': 'AC',
    'hasInternet': 'WiFi',
    'hasStudyCabin': 'Study cabins',
  }),
  ServiceKind('Café', '☕', 'Café', {
    'hasWifi': 'WiFi',
    'hasPowerSockets': 'Power sockets',
    'hasSeating': 'Seating',
  }),
  ServiceKind('Repairs', '🔧', 'Repairs'),
  ServiceKind('Other', '✳️', 'Something else'),
];

/// `priceUnit` values and how they read after the price.
const priceUnits = {
  'month': 'per month',
  'plate': 'per plate',
  'kg': 'per kg',
  'visit': 'per visit',
};
