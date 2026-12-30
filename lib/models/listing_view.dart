import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:buddy/models/amenities.dart';
import 'package:buddy/models/move_in.dart';
import 'package:buddy/models/service_types.dart';
import 'package:buddy/models/sharing_types.dart';
import 'package:buddy/utils/date_helper.dart';
import 'package:buddy/utils/gender_match.dart';
import 'package:buddy/widgets/livora/lv_money_field.dart';

/// A titled block on a detail page. Exactly one of the contents is used.
class DetailSection {
  final String title;
  final List<(String, String)> rows;
  final List<String> chips;
  final String text;

  const DetailSection(
    this.title, {
    this.rows = const [],
    this.chips = const [],
    this.text = '',
  });

  bool get isEmpty => rows.isEmpty && chips.isEmpty && text.trim().isEmpty;
}

/// What a listing shows on cards and detail pages. A value the listing does
/// not have is left out, never replaced with a made-up one.
class ListingView {
  final String title;
  final String location;
  final List<String> photos;
  final String? price;
  final List<String> tags;
  final String? availability;
  final List<(String, String)> highlights;
  final List<DetailSection> sections;
  final String ownerId;
  final String ownerName;
  final String phone;
  final double? lat;
  final double? lng;

  ListingView({
    required this.title,
    required this.location,
    required this.photos,
    this.price,
    this.tags = const [],
    this.availability,
    this.highlights = const [],
    List<DetailSection> sections = const [],
    required this.ownerId,
    required this.ownerName,
    this.phone = '',
    this.lat,
    this.lng,
  }) : sections = [
         for (final s in sections)
           if (!s.isEmpty) s,
       ];

  /// [category] is room, hostel, service or flatmate.
  factory ListingView.of(String category, Map<String, dynamic> data) =>
      switch (category) {
        'hostel' => _hostel(data),
        'service' => _service(data),
        'flatmate' => _flatmate(data),
        _ => _room(data),
      };
}

String _s(dynamic value) => value == null ? '' : '$value'.trim();

num? asNumber(dynamic value) =>
    value is num ? value : num.tryParse(_s(value).replaceAll(',', ''));

DateTime? asDate(dynamic value) => switch (value) {
  Timestamp t => t.toDate(),
  DateTime d => d,
  String s => DateTime.tryParse(s) ?? _dayFirstDate(s),
  _ => null,
};

/// Older listings hold dates as "31-12-2026".
DateTime? _dayFirstDate(String text) {
  final m = RegExp(r'^(\d{1,2})[-/.](\d{1,2})[-/.](\d{4})$').firstMatch(
    text.trim(),
  );
  if (m == null) return null;
  final (day, month) = (int.parse(m[1]!), int.parse(m[2]!));
  final date = DateTime(int.parse(m[3]!), month, day);
  // DateTime turns 31-02 into a day in March
  return date.day == day && date.month == month ? date : null;
}

String rupees(num value) => '₹${formatIndian(value.round())}';

/// Rows that have a value.
List<(String, String)> _rows(List<(String, dynamic)> all) => [
  for (final (label, value) in all)
    if (_s(value).isNotEmpty) (label, _s(value)),
];

String _money(dynamic value) {
  final amount = asNumber(value);
  if (amount == null) return '';
  return amount == 0 ? 'None' : rupees(amount);
}

String _gender(dynamic value) => switch (parseGender(_s(value))) {
  GenderValue.male => 'Men',
  GenderValue.female => 'Women',
  GenderValue.open => 'Anyone',
  GenderValue.unknown => _s(value),
};

/// Photo links in a stable order, cover first.
List<String> photosOf(Map<String, dynamic> data) {
  final found = <String>{};
  void add(dynamic value) {
    if (value is List) {
      value.forEach(add);
    } else if (_s(value).startsWith('http')) {
      found.add(_s(value));
    }
  }

  add(data['firstPhoto']);
  add(data['coverPhoto']);
  final uploaded = data['uploadedPhotos'];
  if (uploaded is Map) {
    add(uploaded['Building Front']);
    final keys = uploaded.keys.map((k) => '$k').toList()..sort();
    for (final key in keys) {
      add(uploaded[key]);
    }
  } else {
    add(uploaded);
  }
  add(data['additionalPhotos']);
  add(data['imageUrl']);
  return found.toList();
}

String _owner(Map<String, dynamic> data) => _s(data['userId'] ?? data['uid']);

/// The number, unless the owner chose not to share it.
String _phone(Map<String, dynamic> data, [String key = 'contact']) =>
    data['sharePhoneNumber'] == false ? '' : _s(data[key]);

double? _coordinate(dynamic value) => asNumber(value)?.toDouble();

String? _availability(dynamic value) {
  final date = asDate(value);
  if (date == null) return null;
  return date.isAfter(DateTime.now())
      ? 'Available from ${DateHelper.formatDate(date)}'
      : 'Available now';
}

ListingView _room(Map<String, dynamic> d) {
  final rent = asNumber(d['rent'] ?? d['price']);
  final wanted = _gender(d['lookingFor']);
  final living = _gender(d['genderComposition']);
  return ListingView(
    title: _s(d['title']),
    location: _s(d['location']),
    photos: photosOf(d),
    price: rent == null ? null : '${rupees(rent)} per month',
    tags: [
      for (final key in ['roomType', 'flatSize', 'furnishing'])
        if (_s(d[key]).isNotEmpty) _s(d[key]),
    ],
    availability: _availability(d['availableFromDate']),
    highlights: _rows([
      ('Rent per month', rent == null ? '' : rupees(rent)),
      ('Deposit', _money(d['deposit'])),
      ('Brokerage', _money(d['brokerage'])),
    ]),
    sections: [
      DetailSection(
        'The place',
        rows: _rows([
          ('Room', d['roomType']),
          ('Flat size', d['flatSize']),
          ('Furnishing', d['furnishing']),
          (
            'Washroom',
            switch (d['hasAttachedBathroom']) {
              true => 'Attached',
              false => 'Shared',
              _ => '',
            },
          ),
          ('Living there now', d['currentFlatmates']),
          ('Most people allowed', d['maxFlatmates']),
        ]),
      ),
      DetailSection(
        'Who it suits',
        rows: _rows([
          ('Looking for', wanted.isEmpty ? living : wanted),
          ('Current flatmates', living == wanted ? '' : living),
          ('Suits', d['occupation']),
          ('Food', d['foodPreference']),
          ('Smoking', d['smokingPolicy']),
          ('Drinking', d['drinkingPolicy']),
          ('Guests', d['guestsPolicy']),
        ]),
      ),
      DetailSection(
        'What it has',
        chips: amenitiesOf(d['facilities']).toList(),
      ),
      DetailSection('Description', text: _s(d['description'])),
    ],
    ownerId: _owner(d),
    ownerName: _s(d['name']),
    phone: _phone(d),
    lat: _coordinate(d['latitude']),
    lng: _coordinate(d['longitude']),
  );
}

ListingView _hostel(Map<String, dynamic> d) {
  final from = asNumber(d['startingAt'] ?? d['rent']);
  final prices = d['sharingPrices'] is Map ? d['sharingPrices'] as Map : {};
  final types = d['roomTypes'];
  final offered =
      types is Map
          ? {
            for (final e in types.entries)
              if (e.value == true) '${e.key}',
          }
          : {
            if (types is List)
              for (final t in types) '$t',
          };
  final sharing = [
    for (final s in sharingTypes)
      if (offered.contains(s.roomTypeKey) || prices[s.id] != null) s,
  ];
  final address =
      _s(d['address']).isEmpty ? _s(d['location']) : _s(d['address']);
  final meals = _s(d['foodType']);
  return ListingView(
    title: _s(d['title'] ?? d['hostelName']),
    location: address,
    photos: photosOf(d),
    price: from == null ? null : 'From ${rupees(from)} per month',
    tags: [
      if (_s(d['hostelType']).isNotEmpty) _s(d['hostelType']),
      if (_s(d['hostelFor']).isNotEmpty)
        'For ${_gender(d['hostelFor']).toLowerCase()}',
      if (meals == 'Veg' || meals == 'Both') 'Meals',
    ],
    availability: _availability(d['availableFromDate']),
    highlights: _rows([
      ('Starting at', from == null ? '' : rupees(from)),
      ('Minimum stay', d['minimumStay']),
      ('Notice period', d['noticePeriod']),
    ]),
    sections: [
      if (sharing.any((s) => asNumber(prices[s.id]) != null))
        DetailSection(
          'Rooms, per person per month',
          rows: _rows([
            for (final s in sharing)
              (
                s.label,
                asNumber(prices[s.id]) == null
                    ? 'Ask for price'
                    : rupees(asNumber(prices[s.id])!),
              ),
          ]),
        )
      else
        DetailSection('Rooms', chips: [for (final s in sharing) s.label]),
      DetailSection(
        'Good to know',
        rows: _rows([
          ('For', _gender(d['hostelFor'])),
          (
            'Meals',
            switch (meals) {
              'Not Provided' => 'Not included',
              'Both' => 'Veg and non-veg',
              _ => meals,
            },
          ),
          ('Curfew', d['entryTime']),
          ('Smoking', d['smokingPolicy']),
          ('Drinking', d['drinkingPolicy']),
          ('Guests', d['guestsPolicy']),
          ('Landmark', d['landmark']),
        ]),
      ),
      DetailSection(
        'What it has',
        chips: amenitiesOf(d['facilities']).toList(),
      ),
      DetailSection('Description', text: _s(d['description'])),
      DetailSection('Offers', text: _s(d['offers'])),
      DetailSection('Special features', text: _s(d['specialFeatures'])),
    ],
    ownerId: _owner(d),
    ownerName: _s(d['contactPerson']),
    phone: _phone(d),
    lat: _coordinate(d['latitude']),
    lng: _coordinate(d['longitude']),
  );
}

/// Services store one price with a unit; older ones only text.
String? servicePrice(Map<String, dynamic> d) {
  final unit = priceUnits[d['priceUnit']];
  final price = asNumber(d['price']);
  if (unit != null && price != null) return '${rupees(price)} $unit';
  final type = _s(d['serviceType']);
  final (text, suffix) = switch (type) {
    'Café' || 'Cafe' => (_s(d['priceRange']), ' per person'),
    'Other' => (_s(d['pricing']), ''),
    'Library' || 'Mess' => (_s(d['charges']), ' per month'),
    _ => (_s(d['charges']), ''),
  };
  if (text.isEmpty) return null;
  final amount = asNumber(text);
  if (amount != null) return '${rupees(amount)}$suffix';
  return RegExp(r'^\d').hasMatch(text) ? '₹$text$suffix' : text;
}

String? serviceHours(Map<String, dynamic> d) {
  final opens = _s(d['openingTime']);
  final closes = _s(d['closingTime']);
  if (opens.isEmpty || closes.isEmpty) return null;
  return '$opens to $closes';
}

/// Whether a service is open at [now], or null when its hours are not known.
({bool open, String text})? openStatus(Map<String, dynamic> d, DateTime now) {
  int? minutes(dynamic value) {
    final m = RegExp(
      r'^(\d{1,2})(?::(\d{2}))?\s*([ap])?',
      caseSensitive: false,
    ).firstMatch(_s(value));
    if (m == null) return null;
    var hour = int.parse(m[1]!);
    final half = m[3]?.toLowerCase();
    if (half != null) hour = hour % 12 + (half == 'p' ? 12 : 0);
    final total = hour * 60 + int.parse(m[2] ?? '0');
    return total < 24 * 60 ? total : null;
  }

  const days = [
    'monday', 'tuesday', 'wednesday', 'thursday', 'friday', 'saturday', //
    'sunday',
  ];
  if (_s(d['offDay']).toLowerCase() == days[now.weekday - 1]) {
    return (open: false, text: 'Closed today');
  }
  final opens = minutes(d['openingTime']);
  final closes = minutes(d['closingTime']);
  if (opens == null || closes == null || opens == closes) return null;
  final at = now.hour * 60 + now.minute;
  final open =
      opens < closes ? at >= opens && at < closes : at >= opens || at < closes;
  return open
      ? (open: true, text: 'Open now, until ${_s(d['closingTime'])}')
      : (open: false, text: 'Closed now, opens ${_s(d['openingTime'])}');
}

ListingView _service(Map<String, dynamic> d) {
  final type = _s(d['serviceType']);
  final kind = serviceKinds.where((k) => k.value == type).firstOrNull;
  final other = _s(d['serviceTypeOther']);
  final label = other.isNotEmpty ? other : kind?.label ?? type;
  final price = servicePrice(d);
  final hours = serviceHours(d);
  final meals = d['mealTimings'];
  final seats = asNumber(d['seatingCapacity']) ?? 0;
  final offDay = _s(d['offDay']);
  final name = _s(d['serviceName'] ?? d['title']);
  return ListingView(
    title: name,
    location: _s(d['location'] ?? d['address']),
    photos: photosOf(d),
    price: price,
    tags: [if (label.isNotEmpty) label, if (hours != null) hours],
    highlights: _rows([('Price', price), ('Type', label)]),
    sections: [
      DetailSection(
        'Good to know',
        rows: _rows([
          ('Hours', hours),
          ('Weekly off', offDay == 'None' ? 'Open every day' : offDay),
          ('Food', d['foodType']),
          (
            'Meals',
            meals is Map
                ? [
                  'Breakfast',
                  'Lunch',
                  'Dinner',
                ].where((m) => meals[m] == true).join(', ')
                : '',
          ),
          ('Cuisine', d['cuisineType']),
          ('Library type', d['libraryType']),
          ('Seats', seats > 0 ? seats : ''),
          ('Useful for', d['usefulness']),
        ]),
      ),
      DetailSection(
        'What it has',
        chips: [
          if (_s(d['acStatus']) == 'AC') 'AC',
          if (d['hasTiffinService'] == true) 'Tiffin',
          for (final e in (kind?.extras ?? const <String, String>{}).entries)
            if (d[e.key] == true) e.value,
        ],
      ),
      DetailSection('Description', text: _s(d['description'])),
    ],
    ownerId: _owner(d),
    ownerName: _s(d['ownerName']).isEmpty ? name : _s(d['ownerName']),
    phone: _phone(d),
    lat: _coordinate(d['latitude']),
    lng: _coordinate(d['longitude']),
  );
}

String? flatmateBudget(Map<String, dynamic> d) {
  final min = asNumber(d['budgetMin'] ?? d['rent'] ?? d['budget']);
  final max = asNumber(d['budgetMax']);
  if (min == null) return null;
  return max == null || max <= min
      ? rupees(min)
      : '${rupees(min)} to ${rupees(max)}';
}

String? flatmateMoveIn(Map<String, dynamic> d) {
  final label = moveInLabels[d['moveIn']];
  if (label != null) return label;
  final date = DateHelper.formatDate(d['moveInDate']);
  return date.isEmpty ? null : date;
}

ListingView _flatmate(Map<String, dynamic> d) {
  final budget = flatmateBudget(d);
  final moveIn = flatmateMoveIn(d);
  final age = _s(d['age']);
  final photo = _s(d['profilePhotoUrl'] ?? d['profilePhoto']);
  final lifestyle = d['lifestyle'];
  return ListingView(
    title: _s(d['name']).isEmpty ? 'Livora member' : _s(d['name']),
    location: _s(d['location']),
    photos: [if (photo.startsWith('http')) photo],
    price: budget == null ? null : '$budget per month',
    tags: [
      if (age.isNotEmpty) age,
      if (_s(d['occupation']).isNotEmpty) _s(d['occupation']),
      if (moveIn != null) moveIn,
    ],
    highlights: _rows([('Monthly budget', budget), ('Moving in', moveIn)]),
    sections: [
      DetailSection('In their words', text: _s(d['bio'])),
      DetailSection(
        'About them',
        rows: _rows([
          ('Age', age),
          ('Gender', d['gender']),
          ('Mostly', d['occupation']),
          ('Food', d['foodPreference']),
          ('Smoking', d['smokingPolicy']),
          ('Drinking', d['drinkingPolicy']),
        ]),
      ),
      DetailSection(
        'What they want',
        rows: _rows([
          ('Living with', _gender(d['preferredFlatmateGender'])),
          ('Room', d['roomType']),
          ('Furnishing', d['furnishing']),
          ('Flat size', d['preferredRoomSize']),
          ('Number of flatmates', d['preferredFlatmates']),
        ]),
      ),
      DetailSection(
        'Lifestyle',
        chips: [
          if (lifestyle is List)
            for (final tag in lifestyle) '$tag',
        ],
      ),
    ],
    ownerId: _owner(d),
    ownerName: _s(d['name']),
    phone: _s(d['phone'] ?? d['contact']),
    lat: _coordinate(d['latitude']),
    lng: _coordinate(d['longitude']),
  );
}

const _shortMonths = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', //
  'Nov', 'Dec',
];

/// "Now" for a date that has passed, else "31 Dec".
String _day(DateTime date, DateTime now) =>
    date.isAfter(now) ? '${date.day} ${_shortMonths[date.month - 1]}' : 'Now';

String _budget(Map<String, dynamic> d) {
  final min = asNumber(d['budgetMin'] ?? d['rent'] ?? d['budget']);
  final max = asNumber(d['budgetMax']);
  if (min == null) return '';
  if (max == null || max <= min) return rupees(min);
  String k(num v) => '${(v / 1000).toStringAsFixed(1).replaceAll('.0', '')}k';
  return min < 1000 ? rupees(max) : '₹${k(min)}–${k(max)}';
}

/// The short facts under a card, always the same ones per kind of listing so
/// cards can be compared. An empty value means the listing does not say.
List<(String, String)> factsOf(
  String category,
  Map<String, dynamic> d, {
  DateTime? now,
}) {
  final at = now ?? DateTime.now();
  final from = asDate(d['availableFromDate']);
  final available = from == null ? '' : _day(from, at);
  switch (category) {
    case 'hostel':
      final prices = d['sharingPrices'] is Map ? d['sharingPrices'] as Map : {};
      final types = d['roomTypes'];
      final beds = [
        for (final (i, s) in sharingTypes.indexed)
          if (prices[s.id] != null ||
              (types is Map && types[s.roomTypeKey] == true) ||
              (types is List && types.contains(s.roomTypeKey)))
            i == 3 ? '4+' : '${i + 1}',
      ];
      final meals = _s(d['foodType']);
      return [
        ('For', _gender(d['hostelFor'])),
        ('Sharing', beds.join(', ')),
        (
          'Meals',
          meals.isEmpty
              ? ''
              : meals == 'Not Provided'
              ? 'No'
              : 'Yes',
        ),
        ('Available from', available),
      ];
    case 'service':
      // The type and whether it is open now are shown beside the name
      return [
        ('Opens', _s(d['openingTime'])),
        ('Closes', _s(d['closingTime'])),
        ('Weekly off', _s(d['offDay'])),
        ...switch (_s(d['serviceType'])) {
          'Mess' => [('Food', _s(d['foodType']))],
          'Library' => [('Seats', _seats(d))],
          'Café' || 'Cafe' => [('Cuisine', _s(d['cuisineType']))],
          _ => const <(String, String)>[],
        },
      ];
    case 'flatmate':
      final date = asDate(d['moveInDate']);
      return [
        ('Budget', _budget(d)),
        (
          'Move-in',
          switch (d['moveIn']) {
            'now' => 'Now',
            'browsing' => 'Flexible',
            _ =>
              moveInLabels[d['moveIn']] ?? (date == null ? '' : _day(date, at)),
          },
        ),
        ('Room', _s(d['roomType']).replaceAll(' Room', '')),
        ('Prefers', _gender(d['preferredFlatmateGender'])),
      ];
    default:
      final wanted = _gender(d['lookingFor']);
      return [
        ('Room', _s(d['roomType']).replaceAll(' Room', '')),
        ('Flat', _s(d['flatSize'])),
        ('Open to', wanted.isEmpty ? _gender(d['genderComposition']) : wanted),
        ('Available from', available),
      ];
  }
}

String _seats(Map<String, dynamic> d) {
  final seats = asNumber(d['seatingCapacity']) ?? 0;
  return seats > 0 ? '${seats.round()}' : '';
}

/// What kind of business a PG or service is, such as "PG" or "Laundry".
String businessType(String category, Map<String, dynamic> d) {
  if (category == 'hostel') return _s(d['hostelType']);
  final other = _s(d['serviceTypeOther']);
  return other.isNotEmpty ? other : _s(d['serviceType']);
}

/// "PG for women", or only the part the listing says.
String businessLine(String category, Map<String, dynamic> d) {
  final type = businessType(category, d);
  if (category != 'hostel') return type;
  final who = _gender(d['hostelFor']).toLowerCase();
  if (who.isEmpty) return type;
  return '${type.isEmpty ? 'Stay' : type} for $who';
}

const weekDays = [
  'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', //
  'Sunday',
];

/// Hours for each day from Monday, null on the weekly off. Null as a whole
/// when the listing does not give both its hours and its weekly off.
List<String?>? weekHours(Map<String, dynamic> d) {
  final hours = serviceHours(d);
  final off = _s(d['offDay']);
  if (hours == null || (off != 'None' && !weekDays.contains(off))) return null;
  return [for (final day in weekDays) day == off ? null : hours];
}

/// People living in a room and the most it takes, when the listing says both.
({int living, int most})? spotsOf(Map<String, dynamic> d) {
  final living = asNumber(d['currentFlatmates'])?.toInt();
  final most = asNumber(d['maxFlatmates'])?.toInt();
  if (living == null || most == null || living < 0 || most < living) {
    return null;
  }
  return most == 0 ? null : (living: living, most: most);
}

/// When a place frees up or a person moves in, for sorting. Null is unknown.
DateTime? soonest(String category, Map<String, dynamic> d, DateTime now) {
  if (category != 'flatmate') return asDate(d['availableFromDate']);
  return switch (d['moveIn']) {
    'now' => now,
    'this_month' => DateTime(now.year, now.month + 1, 0),
    'next_month' => DateTime(now.year, now.month + 1, 1),
    'browsing' => null,
    _ => asDate(d['moveInDate']),
  };
}
