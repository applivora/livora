/// Gender filtering for listings.
///
/// Stored values vary by form: "Male Only", "Female Only", "Mixed", "Male",
/// "Female", "Any", "Other". Substring matching is wrong here because
/// "female" contains "male".
enum GenderValue { male, female, open, unknown }

GenderValue parseGender(String? raw) {
  switch ((raw ?? '').trim().toLowerCase()) {
    case 'male':
    case 'male only':
    case 'men':
      return GenderValue.male;
    case 'female':
    case 'female only':
    case 'women':
      return GenderValue.female;
    case 'mixed':
    case 'any':
    case 'anyone':
    case 'all':
      return GenderValue.open;
    default:
      return GenderValue.unknown;
  }
}

/// Whether a listing value passes the chosen filter.
///
/// Men's and women's filters also include listings open to anyone.
bool matchesGenderFilter(String? filter, String? listingValue) {
  final wanted = parseGender(filter);
  if (filter == null || filter.isEmpty || filter == 'All' || filter == 'Any') {
    return true;
  }
  final actual = parseGender(listingValue);
  switch (wanted) {
    case GenderValue.male:
    case GenderValue.female:
      return actual == wanted || actual == GenderValue.open;
    case GenderValue.open:
      return actual == GenderValue.open;
    case GenderValue.unknown:
      return true;
  }
}
