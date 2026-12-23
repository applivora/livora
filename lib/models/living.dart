/// Data and sums behind the Living tab.
library;

class ChecklistItem {
  final String id;
  final String label;

  /// Explore service type this leads to, or null.
  final String? leadsTo;

  const ChecklistItem(this.id, this.label, [this.leadsTo]);
}

const _studentChecklist = [
  ChecklistItem('deposit_receipt', 'Collect the deposit receipt'),
  ChecklistItem('food', 'Sort out food', 'Mess'),
  ChecklistItem('mattress', 'Mattress and study table'),
  ChecklistItem('laundry', 'Find laundry', 'Laundry'),
  ChecklistItem('photos', 'Photograph the room for the deposit'),
  ChecklistItem('wifi', 'Get the WiFi password'),
];

const _workingChecklist = [
  ChecklistItem('agreement', 'Sign the rent agreement'),
  ChecklistItem('police', 'Ask the owner about police verification'),
  ChecklistItem('furniture', 'Bed and appliances'),
  ChecklistItem('clean', 'Deep clean before moving in', 'Cleaning'),
  ChecklistItem('photos', 'Photograph the flat for the deposit'),
  ChecklistItem('broadband', 'Book broadband'),
];

List<ChecklistItem> checklistFor(String? persona) =>
    persona == 'student' ? _studentChecklist : _workingChecklist;

class ChecklistState {
  final Set<String> done;
  final bool dismissed;

  const ChecklistState({this.done = const {}, this.dismissed = false});

  factory ChecklistState.fromMap(Map<String, dynamic>? data) => ChecklistState(
    done: {
      if (data?['done'] is List)
        for (final id in data!['done'] as List) '$id',
    },
    dismissed: data?['dismissed'] == true,
  );

  int doneOf(List<ChecklistItem> items) =>
      items.where((i) => done.contains(i.id)).length;

  bool finished(List<ChecklistItem> items) =>
      dismissed || doneOf(items) == items.length;
}

/// A company shown in the Living tab. Only an admin can add one, and only
/// active ones are loaded.
class LivingPartner {
  final String id;
  final String name;
  final String category; // help | cleaning | furniture | laundry | repairs
  final String tagline;
  final List<String> cityIds;
  final List<String> personas;
  final Uri webUrl;
  final Uri? iosUrl;
  final String? referralParam; // such as "ref=livora"
  final bool isPaidPartner;
  final int priority;

  const LivingPartner({
    required this.id,
    required this.name,
    required this.category,
    this.tagline = '',
    required this.cityIds,
    this.personas = const [],
    required this.webUrl,
    this.iosUrl,
    this.referralParam,
    this.isPaidPartner = false,
    this.priority = 0,
  });

  /// Null when the document is inactive, incomplete or not https.
  static LivingPartner? fromMap(String id, Map<String, dynamic> d) {
    Uri? https(dynamic value) {
      final uri = value is String ? Uri.tryParse(value) : null;
      return uri != null && uri.scheme == 'https' && uri.host.isNotEmpty
          ? uri
          : null;
    }

    List<String> strings(dynamic value) => [
      if (value is List)
        for (final v in value) '$v',
    ];

    final web = https(d['webUrl']);
    final name = '${d['name'] ?? ''}'.trim();
    if (d['isActive'] != true || web == null || name.isEmpty) return null;
    final referral = d['referralParam'];
    return LivingPartner(
      id: id,
      name: name,
      category: '${d['category'] ?? ''}',
      tagline: '${d['tagline'] ?? ''}',
      cityIds: strings(d['cityIds']),
      personas: strings(d['personas']),
      webUrl: web,
      iosUrl: https(d['iosUrl']),
      referralParam: referral is String && referral.isNotEmpty ? referral : null,
      isPaidPartner: d['isPaidPartner'] == true,
      priority: d['priority'] is num ? (d['priority'] as num).toInt() : 0,
    );
  }

  bool visibleTo({String? cityId, String? persona}) =>
      cityIds.contains(cityId) &&
      (personas.isEmpty ||
          persona == null ||
          persona == 'both' ||
          personas.contains(persona));

  Uri link({bool ios = false}) {
    final base = ios ? iosUrl ?? webUrl : webUrl;
    if (referralParam == null) return base;
    return base.replace(
      queryParameters: {
        ...base.queryParameters,
        ...Uri.splitQueryString(referralParam!),
      },
    );
  }
}

/// Equal shares in whole rupees that add up to exactly [total].
List<int> splitEqually(int total, int people) {
  if (people <= 0) return const [];
  final share = total ~/ people;
  final extra = total % people;
  return [for (var i = 0; i < people; i++) share + (i < extra ? 1 : 0)];
}
