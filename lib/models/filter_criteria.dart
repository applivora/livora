import 'package:buddy/models/sharing_types.dart';

/// Filter criteria model for Rooms, Flatmates, Hostels, and Services
class FilterCriteria {
  /// Top of the budget slider, meaning this much or more.
  static const double budgetLimit = 50000;

  final double minBudget;
  final double maxBudget;
  final String location;
  final String genderPreference; // 'All', 'Male', 'Female', 'Any'
  final DateTime? moveInDate;
  final String roomType; // 'All', 'Private', 'Shared'
  final String flatSize; // 'All', '1RK', '1BHK', '2BHK', etc.
  final List<String> amenities;
  final List<String> lifestyleTags;

  const FilterCriteria({
    this.minBudget = 0,
    this.maxBudget = 50000,
    this.location = 'All Cities',
    this.genderPreference = 'All',
    this.moveInDate,
    this.roomType = 'All',
    this.flatSize = 'All',
    this.amenities = const [],
    this.lifestyleTags = const [],
  });

  bool get isActive {
    return minBudget > 0 ||
        maxBudget < 50000 ||
        (location.isNotEmpty && location != 'All Cities') ||
        genderPreference != 'All' ||
        moveInDate != null ||
        roomType != 'All' ||
        flatSize != 'All' ||
        amenities.isNotEmpty ||
        lifestyleTags.isNotEmpty;
  }

  int get activeCount {
    int count = 0;
    if (minBudget > 0 || maxBudget < 50000) count++;
    if (location.isNotEmpty && location != 'All Cities') count++;
    if (genderPreference != 'All') count++;
    if (moveInDate != null) count++;
    if (roomType != 'All') count++;
    if (flatSize != 'All') count++;
    if (amenities.isNotEmpty) count += amenities.length;
    if (lifestyleTags.isNotEmpty) count += lifestyleTags.length;
    return count;
  }

  FilterCriteria copyWith({
    double? minBudget,
    double? maxBudget,
    String? location,
    String? genderPreference,
    DateTime? moveInDate,
    String? roomType,
    String? flatSize,
    List<String>? amenities,
    List<String>? lifestyleTags,
    bool clearMoveIn = false,
  }) {
    return FilterCriteria(
      minBudget: minBudget ?? this.minBudget,
      maxBudget: maxBudget ?? this.maxBudget,
      location: location ?? this.location,
      genderPreference: genderPreference ?? this.genderPreference,
      moveInDate: clearMoveIn ? null : moveInDate ?? this.moveInDate,
      roomType: roomType ?? this.roomType,
      flatSize: flatSize ?? this.flatSize,
      amenities: amenities ?? List.from(this.amenities),
      lifestyleTags: lifestyleTags ?? List.from(this.lifestyleTags),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'minBudget': minBudget,
      'maxBudget': maxBudget,
      'location': location,
      'genderPreference': genderPreference,
      'moveInDate': moveInDate?.toIso8601String(),
      'roomType': roomType,
      'flatSize': flatSize,
      'amenities': amenities,
      'lifestyleTags': lifestyleTags,
    };
  }

  factory FilterCriteria.fromMap(Map<String, dynamic> map) {
    return FilterCriteria(
      minBudget: (map['minBudget'] as num?)?.toDouble() ?? 0,
      maxBudget: (map['maxBudget'] as num?)?.toDouble() ?? 50000,
      location: map['location'] ?? 'All Cities',
      genderPreference: map['genderPreference'] ?? 'All',
      moveInDate:
          map['moveInDate'] != null
              ? DateTime.tryParse(map['moveInDate'])
              : null,
      roomType: map['roomType'] ?? 'All',
      flatSize: map['flatSize'] ?? 'All',
      amenities: List<String>.from(map['amenities'] ?? []),
      lifestyleTags: List<String>.from(map['lifestyleTags'] ?? []),
    );
  }

  /// Convenience alias for [location], used by filtering pages
  String? get locality => (location.isNotEmpty && location != 'All Cities') ? location : null;

  /// Convenience alias for [genderPreference], used by filtering pages
  String? get gender => (genderPreference != 'All') ? genderPreference : null;

  /// [roomType] also holds a sharing type for PGs and a type for services.
  String get roomTypeLabel => [
    for (final s in sharingTypes)
      if (s.roomTypeKey == roomType) s.label,
    roomType,
  ].first;

  /// Returns a human-readable summary of the active filters
  String formatSummary() {
    final parts = <String>[];
    if (location.isNotEmpty && location != 'All Cities') parts.add(location);
    if (minBudget > 0 || maxBudget < 50000) {
      parts.add('₹${minBudget.toInt()}-${maxBudget >= 50000 ? '50k+' : '₹${maxBudget.toInt()}'}');
    }
    if (genderPreference != 'All') parts.add(genderPreference);
    if (roomType != 'All') parts.add(roomTypeLabel);
    if (flatSize != 'All') parts.add(flatSize);
    if (amenities.isNotEmpty) parts.add('${amenities.length} amenities');
    if (lifestyleTags.isNotEmpty) parts.add('${lifestyleTags.length} tags');
    return parts.isEmpty ? 'No filters' : parts.join(' · ');
  }

  static const FilterCriteria empty = FilterCriteria();
}
