/// Answers given before sign-up. Saved locally, then written to
/// `users/{uid}.prefs`.
class OnboardingDraft {
  String? goal; // room | flatmate | list_room | business
  String? persona; // student | working | both
  String? cityId;
  String areaLabel;
  double? lat;
  double? lng;
  int? budgetMin;
  int? budgetMax;
  String? moveIn; // now | this_month | next_month | browsing

  OnboardingDraft({
    this.goal,
    this.persona,
    this.cityId,
    this.areaLabel = '',
    this.lat,
    this.lng,
    this.budgetMin,
    this.budgetMax,
    this.moveIn,
  });

  /// Reads `users/{uid}.prefs`, tolerating missing or odd values.
  factory OnboardingDraft.fromPrefs(dynamic prefs) {
    if (prefs is! Map) return OnboardingDraft();
    final area = prefs['area'] is Map ? prefs['area'] as Map : const {};
    String? string(dynamic v) => v is String && v.isNotEmpty ? v : null;
    double? decimal(dynamic v) => v is num ? v.toDouble() : null;
    int? whole(dynamic v) => v is num ? v.round() : null;
    return OnboardingDraft(
      goal: string(prefs['goal']),
      persona: string(prefs['persona']),
      cityId: string(area['cityId']),
      areaLabel: string(area['label']) ?? '',
      lat: decimal(area['lat']),
      lng: decimal(area['lng']),
      budgetMin: whole(prefs['budgetMin']),
      budgetMax: whole(prefs['budgetMax']),
      moveIn: string(prefs['moveIn']),
    );
  }

  bool get hasPlace => areaLabel.isNotEmpty || cityId != null;

  bool get isSeeker => goal == 'room' || goal == 'flatmate';

  factory OnboardingDraft.fromJson(Map<String, dynamic> json) =>
      OnboardingDraft(
        goal: json['goal'] as String?,
        persona: json['persona'] as String?,
        cityId: json['cityId'] as String?,
        areaLabel: json['areaLabel'] as String? ?? '',
        lat: (json['lat'] as num?)?.toDouble(),
        lng: (json['lng'] as num?)?.toDouble(),
        budgetMin: json['budgetMin'] as int?,
        budgetMax: json['budgetMax'] as int?,
        moveIn: json['moveIn'] as String?,
      );

  Map<String, dynamic> toJson() => {
    'goal': goal,
    'persona': persona,
    'cityId': cityId,
    'areaLabel': areaLabel,
    'lat': lat,
    'lng': lng,
    'budgetMin': budgetMin,
    'budgetMax': budgetMax,
    'moveIn': moveIn,
  };

  /// Only answered fields, so merging never erases earlier preferences.
  Map<String, dynamic> toPrefs() => {
    if (goal != null) 'goal': goal,
    if (persona != null) 'persona': persona,
    if (areaLabel.isNotEmpty || cityId != null)
      'area': {
        'label': areaLabel,
        'cityId': cityId,
        'lat': lat,
        'lng': lng,
      },
    if (budgetMin != null) 'budgetMin': budgetMin,
    if (budgetMax != null) 'budgetMax': budgetMax,
    if (moveIn != null) 'moveIn': moveIn,
  };

  /// One line such as "Room near Kothrud, ₹6–10k, this month".
  String summary(String? cityName) {
    final what = switch (goal) {
      'flatmate' => 'Flatmate',
      'list_room' => 'Listing my room',
      'business' => 'Listing my PG or service',
      _ => 'Room',
    };
    final place =
        areaLabel.isNotEmpty ? areaLabel.split(',').first : cityName ?? '';
    String k(int v) {
      if (v < 1000) return '$v';
      final thousands = (v / 1000).toStringAsFixed(1);
      return '${thousands.replaceAll('.0', '')}k';
    }

    final budget = switch ((budgetMin, budgetMax)) {
      (final int a, final int b) =>
        '₹${k(a).replaceAll('k', b >= 1000 && a >= 1000 ? '' : 'k')}–${k(b)}',
      (final int a, null) => 'from ₹${k(a)}',
      (null, final int b) => 'up to ₹${k(b)}',
      _ => null,
    };
    final when = switch (moveIn) {
      'now' => 'right now',
      'this_month' => 'this month',
      'next_month' => 'next month',
      'browsing' => 'just looking',
      _ => null,
    };
    return [
      place.isEmpty ? what : '$what near $place',
      if (budget != null) budget,
      if (when != null) when,
    ].join(', ');
  }
}
