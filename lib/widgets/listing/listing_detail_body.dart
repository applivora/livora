import 'package:flutter/material.dart';
import 'package:buddy/config/category_style.dart';
import 'package:buddy/config/livora_tokens.dart';
import 'package:buddy/models/amenities.dart';
import 'package:buddy/models/listing_view.dart';
import 'package:buddy/models/sharing_types.dart';
import 'package:buddy/widgets/common/verification_badge.dart';
import 'package:buddy/widgets/listing/listing_facts.dart';
import 'package:buddy/widgets/listing/listing_photo.dart';
import 'package:buddy/widgets/livora/lv_section.dart';

const _rowIcons = {
  'Furnishing': Icons.chair_outlined,
  'Bathroom': Icons.bathtub_outlined,
  'Flat size': Icons.home_outlined,
  'Number of flatmates': Icons.groups_outlined,
  'Looking for': Icons.person_search_outlined,
  'Current flatmates': Icons.group_outlined,
  'Occupation': Icons.work_outline,
  'Food': Icons.restaurant_outlined,
  'Meals': Icons.restaurant_outlined,
  'Cuisine': Icons.ramen_dining_outlined,
  'Smoking': Icons.smoking_rooms_outlined,
  'Drinking': Icons.local_bar_outlined,
  'Guests': Icons.emoji_people_outlined,
  'Curfew': Icons.nightlight_outlined,
  'Landmark': Icons.assistant_photo_outlined,
  'Minimum stay': Icons.event_available_outlined,
  'Notice period': Icons.event_busy_outlined,
  'Hours': Icons.schedule,
  'Weekly off': Icons.event_busy_outlined,
  'Library type': Icons.menu_book_outlined,
  'Seats': Icons.event_seat_outlined,
  'Useful for': Icons.thumb_up_outlined,
};

const _amenityIcons = {
  'WiFi': Icons.wifi,
  'Attached Washroom': Icons.shower_outlined,
  'Air Conditioner': Icons.ac_unit,
  'AC': Icons.ac_unit,
  'Geyser': Icons.hot_tub_outlined,
  'Washing Machine': Icons.local_laundry_service_outlined,
  'Laundry': Icons.local_laundry_service_outlined,
  'Refrigerator': Icons.kitchen_outlined,
  'Kitchen Access': Icons.countertops_outlined,
  'RO Water': Icons.water_drop_outlined,
  'Power Backup': Icons.battery_charging_full,
  'Power sockets': Icons.power_outlined,
  'Parking': Icons.local_parking,
  'Balcony': Icons.balcony,
  'Gym': Icons.fitness_center,
  'Housekeeping': Icons.cleaning_services_outlined,
  'CCTV Security': Icons.videocam_outlined,
  'Study Table': Icons.desk_outlined,
  'Study cabins': Icons.desk_outlined,
  'Cupboard': Icons.door_sliding_outlined,
  'Lift': Icons.elevator_outlined,
  'Tiffin': Icons.lunch_dining_outlined,
  'Delivers': Icons.delivery_dining_outlined,
  'Seating': Icons.chair_outlined,
};

/// Sharing options of a PG that have a price.
List<(SharingType, num)> pricedSharing(Map<String, dynamic> data) {
  final prices = data['sharingPrices'];
  return [
    if (prices is Map)
      for (final s in sharingTypes)
        if (asNumber(prices[s.id]) case final price?) (s, price),
  ];
}

/// Colour for links and buttons. Rooms and people use the app's blue.
Color detailAccent(BuildContext context, String category) =>
    category == 'flatmate' || category == 'room'
        ? context.tokens.primaryText
        : CategoryStyle.of(category).accent(context);

/// Top of a person's profile, tinted with the colours of their avatar.
class PersonHero extends StatelessWidget {
  final Map<String, dynamic> data;
  final ListingView view;

  const PersonHero({super.key, required this.data, required this.view});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final rows = {
      for (final s in view.sections)
        for (final (label, value) in s.rows) label: value,
    };
    final about = [
      for (final key in ['Age', 'Gender', 'Mostly'])
        if (rows[key] case final value?) value,
    ].join(' · ');
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            personColors(view.title).first.withValues(alpha: 0.42),
            personColors(view.title).first.withValues(alpha: 0),
          ],
        ),
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          LivoraTokens.space16,
          MediaQuery.paddingOf(context).top + 56,
          LivoraTokens.space16,
          LivoraTokens.space4,
        ),
        child: Column(
          children: [
            PersonAvatar(
              url: view.photos.firstOrNull,
              name: view.title,
              size: 116,
            ),
            const SizedBox(height: 14),
            _Title(view: view, center: true),
            if (about.isNotEmpty)
              Text(about, style: t.row, textAlign: TextAlign.center),
            if (view.location.isNotEmpty)
              Text(
                view.location,
                style: t.row.copyWith(color: t.textSecondary),
                textAlign: TextAlign.center,
              ),
          ],
        ),
      ),
    );
  }
}

class _Title extends StatelessWidget {
  final ListingView view;
  final bool center;

  const _Title({required this.view, this.center = false});

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Text.rich(
      TextSpan(
        text: view.title,
        children: [
          if (view.ownerId.isNotEmpty)
            WidgetSpan(
              alignment: PlaceholderAlignment.middle,
              child: Padding(
                padding: const EdgeInsets.only(left: 7),
                child: VerificationBadge(userId: view.ownerId, size: 22),
              ),
            ),
        ],
      ),
      style: context.tokens.display,
      textAlign: center ? TextAlign.center : TextAlign.start,
    ),
  );
}

/// Everything under the photos or profile, in grouped cards.
class ListingDetailBody extends StatelessWidget {
  final String category;
  final Map<String, dynamic> data;
  final ListingView view;

  /// Chosen PG room type.
  final String? sharing;
  final ValueChanged<String>? onSharing;
  final VoidCallback? onMap;
  final VoidCallback? onReport;

  /// Placed after the facts, such as a vibe match.
  final Widget? extra;

  /// Placed before the report button, such as similar places.
  final List<Widget> more;

  /// For opening hours.
  final DateTime? now;

  const ListingDetailBody({
    super.key,
    required this.category,
    required this.data,
    required this.view,
    this.sharing,
    this.onSharing,
    this.onMap,
    this.onReport,
    this.extra,
    this.more = const [],
    this.now,
  });

  bool get _isPerson => category == 'flatmate';
  bool get _isBusiness => category == 'hostel' || category == 'service';

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final at = now ?? DateTime.now();
    final rows = {
      for (final s in [...view.sections])
        for (final (label, value) in s.rows) label: value,
      for (final (label, value) in view.highlights) label: value,
    };
    final chips = {
      for (final s in view.sections)
        if (s.chips.isNotEmpty) s.title: s.chips,
    };
    final texts = {
      for (final s in view.sections)
        if (s.text.isNotEmpty) s.title: s.text,
    };
    // Reads 'Washroom' from the listing and shows 'Bathroom'
    List<(String, String)> pick(List<String> labels) => [
      for (final label in labels)
        if (rows[label.split('=').first] case final value?)
          (label.split('=').last, value),
    ];
    final amenities = chips['What it has'] ?? const <String>[];
    final sections = switch (category) {
      'hostel' => [
        _roomTypes(context, chips['Rooms'] ?? const []),
        if (texts.remove('Offers') case final offer?) _offer(context, offer),
        if (texts.remove('Description') case final about?)
          _text(context, 'About this place', about),
        _group(
          context,
          'Stay terms',
          pick(['Meals', 'Curfew', 'Minimum stay', 'Notice period']),
        ),
        _amenities(context, amenities),
        _group(context, 'House rules', pick(['Smoking', 'Drinking', 'Guests'])),
      ],
      'service' => [
        _hours(context, at, pick(['Hours', 'Weekly off'])),
        if (texts.remove('Description') case final about?)
          _text(context, 'About this business', about),
        _group(
          context,
          'Service details',
          pick([
            'Price',
            'Food',
            'Meals',
            'Cuisine',
            'Library type',
            'Seats',
            'Useful for',
          ]),
        ),
        _amenities(context, amenities, title: 'Facilities'),
      ],
      'flatmate' => [
        if (texts['In their words'] case final bio?)
          _text(context, 'About', bio),
        _pills(context, 'Interests', chips['Lifestyle'] ?? const []),
        _group(
          context,
          'Looking for',
          pick(['Flat size', 'Furnishing', 'Number of flatmates']),
        ),
        _group(context, 'Lifestyle', pick(['Food', 'Smoking', 'Drinking'])),
      ],
      _ => [
        _cost(context),
        _group(
          context,
          'Flatmates',
          pick(['Looking for', 'Current flatmates', 'Suits=Occupation']),
          first: _people(context),
        ),
        _group(context, 'The flat', pick(['Furnishing', 'Washroom=Bathroom'])),
        _amenities(context, amenities),
        _group(
          context,
          'House rules',
          pick(['Food', 'Smoking', 'Drinking', 'Guests']),
        ),
      ],
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_isBusiness)
          Padding(
            padding: const EdgeInsets.only(bottom: LivoraTokens.space8),
            child: _businessTitle(context),
          )
        else if (!_isPerson)
          _Title(view: view),
        if (!_isPerson) _location(context),
        const SizedBox(height: LivoraTokens.space8),
        LvCard(child: ListingFacts(factsOf(category, data, now: at))),
        if (extra != null) ...[
          const SizedBox(height: LivoraTokens.space16),
          extra!,
        ],
        ...sections,
        for (final e in texts.entries)
          if (e.key != 'In their words') _text(context, e.key, e.value),
        if (!_isPerson &&
            view.ownerName.isNotEmpty &&
            !(category == 'service' && view.ownerName == view.title))
          _owner(context),
        ...more,
        if (onReport != null)
          Padding(
            padding: const EdgeInsets.only(top: LivoraTokens.space16),
            child: Center(
              child: TextButton(
                onPressed: onReport,
                style: TextButton.styleFrom(
                  foregroundColor: t.danger,
                  minimumSize: const Size(0, LivoraTokens.minTouch),
                ),
                child: Text(
                  _isPerson ? 'Report this profile' : 'Report this listing',
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _businessTitle(BuildContext context) {
    final t = context.tokens;
    final line = businessLine(category, data);
    return Row(
      children: [
        BusinessMark(
          category: category,
          name: view.title,
          type: '${data['serviceType'] ?? ''}',
          size: 60,
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (line.isNotEmpty)
                Text(
                  line,
                  style: t.body.copyWith(
                    color: detailAccent(context, category),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              _Title(view: view),
            ],
          ),
        ),
      ],
    );
  }

  Widget _location(BuildContext context) {
    final t = context.tokens;
    final landmark = '${data['landmark'] ?? ''}'.trim();
    final near =
        RegExp(
              r'^(near|opp|behind|beside|next)',
              caseSensitive: false,
            ).hasMatch(landmark)
            ? landmark
            : 'Near $landmark';
    if (view.location.isEmpty) return const SizedBox.shrink();
    return Row(
      children: [
        Expanded(
          child: Text(
            category == 'hostel' && landmark.isNotEmpty
                ? '${view.location}\n$near'
                : view.location,
            style: t.row.copyWith(color: t.textSecondary),
          ),
        ),
        if (onMap != null)
          TextButton(
            onPressed: onMap,
            style: TextButton.styleFrom(
              foregroundColor: detailAccent(context, category),
              padding: const EdgeInsets.only(left: LivoraTokens.space12),
              minimumSize: const Size(0, LivoraTokens.minTouch),
            ),
            child: const Text('View on map'),
          )
        else
          const SizedBox(height: LivoraTokens.minTouch),
      ],
    );
  }

  Widget _section(
    BuildContext context,
    String title,
    Widget child, {
    String? note,
  }) => Padding(
    padding: const EdgeInsets.only(top: LivoraTokens.space32),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(title, style: context.tokens.section),
        ),
        if (note != null)
          Text(
            note,
            style: context.tokens.label.copyWith(fontWeight: FontWeight.w400),
          ),
        const SizedBox(height: 10),
        child,
      ],
    ),
  );

  /// Card of rows with thin lines between them that start at the text.
  Widget _group(
    BuildContext context,
    String title,
    List<(String, String)> rows, {
    Widget? first,
    bool lastIsTotal = false,
  }) {
    if (rows.isEmpty && first == null) return const SizedBox.shrink();
    final t = context.tokens;
    final all = [
      if (first != null) first,
      for (final (i, (label, value)) in rows.indexed)
        _row(
          context,
          label,
          value,
          strong: lastIsTotal && i == rows.length - 1,
        ),
    ];
    return _section(
      context,
      title,
      Material(
        color: t.surface,
        borderRadius: BorderRadius.circular(LivoraTokens.radiusCard),
        child: Padding(
          padding: const EdgeInsets.only(left: LivoraTokens.space16),
          child: Column(
            children: [
              for (final (i, child) in all.indexed) ...[
                if (i > 0) Divider(height: 1, thickness: 1, color: t.border),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    0,
                    12,
                    LivoraTokens.space16,
                    12,
                  ),
                  child: child,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _row(
    BuildContext context,
    String label,
    String value, {
    bool strong = false,
  }) {
    final t = context.tokens;
    final icon = _rowIcons[label];
    final weight = strong ? FontWeight.w600 : FontWeight.w400;
    return MergeSemantics(
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 26),
        child: LayoutBuilder(
          builder:
              (context, box) => Row(
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 22, color: t.textSecondary),
                    const SizedBox(width: LivoraTokens.space12),
                  ],
                  ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: box.maxWidth * 0.62),
                    child: Text(
                      label,
                      style: t.row.copyWith(fontWeight: weight),
                    ),
                  ),
                  const SizedBox(width: LivoraTokens.space12),
                  Expanded(
                    child: Text(
                      value,
                      style: t.row.copyWith(
                        fontWeight: weight,
                        color: strong ? t.textPrimary : t.textSecondary,
                      ),
                      textAlign: TextAlign.end,
                    ),
                  ),
                ],
              ),
        ),
      ),
    );
  }

  Widget _cost(BuildContext context) {
    final rent = asNumber(data['rent'] ?? data['price']);
    final deposit = asNumber(data['deposit']);
    final brokerage = asNumber(data['brokerage']);
    String money(num v) => v == 0 ? 'None' : rupees(v);
    return _group(context, 'Cost', [
      if (rent != null) ('Monthly rent', rupees(rent)),
      if (deposit != null) ('Security deposit', money(deposit)),
      if (brokerage != null) ('Brokerage', money(brokerage)),
      if (rent != null && deposit != null)
        (
          brokerage == null ? 'To move in, before brokerage' : 'To move in',
          rupees(rent + deposit + (brokerage ?? 0)),
        ),
    ], lastIsTotal: rent != null && deposit != null);
  }

  /// One figure per place: filled is taken, outlined is free.
  Widget? _people(BuildContext context) {
    final t = context.tokens;
    final spots = spotsOf(data);
    if (spots == null) {
      final living = asNumber(data['currentFlatmates'])?.toInt();
      return living == null || living < 0
          ? null
          : _row(context, 'Living here now', '$living');
    }
    final open = spots.most - spots.living;
    return Row(
      children: [
        if (spots.most <= 5) ...[
          for (var i = 0; i < spots.most; i++)
            Container(
              width: 36,
              height: 36,
              margin: const EdgeInsets.only(right: 6),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: i < spots.living ? t.primaryFill : null,
                border:
                    i < spots.living
                        ? null
                        : Border.all(color: t.textSecondary, width: 1.5),
              ),
              child: Icon(
                Icons.person_outline,
                size: 19,
                color: i < spots.living ? t.onPrimary : t.textSecondary,
              ),
            ),
          const SizedBox(width: LivoraTokens.space8),
        ],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                open == 0
                    ? 'Full now'
                    : '$open ${open == 1 ? 'spot' : 'spots'} open',
                style: t.row.copyWith(fontWeight: FontWeight.w600),
              ),
              Text(
                spots.living == 0
                    ? 'No one living here yet'
                    : '${spots.living} of ${spots.most} living here',
                style: t.label.copyWith(fontWeight: FontWeight.w400),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget? _openNow(BuildContext context, DateTime at) {
    final t = context.tokens;
    final status = openStatus(data, at);
    if (status == null) return null;
    final color = status.open ? t.success : t.danger;
    return Row(
      children: [
        SizedBox(width: 22, child: Icon(Icons.circle, size: 12, color: color)),
        const SizedBox(width: LivoraTokens.space12),
        Expanded(
          child: Text(
            status.text,
            style: t.row.copyWith(color: color, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }

  /// Status now and the whole week, today in bold.
  Widget _hours(
    BuildContext context,
    DateTime at,
    List<(String, String)> rows,
  ) {
    final t = context.tokens;
    final week = weekHours(data);
    final status = _openNow(context, at);
    if (week == null) {
      return _group(context, 'Business hours', rows, first: status);
    }
    return _group(
      context,
      'Business hours',
      const [],
      first: Column(
        children: [
          if (status != null) ...[
            status,
            const SizedBox(height: LivoraTokens.space12),
          ],
          for (final (i, hours) in week.indexed)
            MergeSemantics(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: Text(
                        weekDays[i],
                        style: t.body.copyWith(
                          fontWeight:
                              i == at.weekday - 1 ? FontWeight.w700 : null,
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 3,
                      child: Text(
                        hours ?? 'Closed',
                        textAlign: TextAlign.end,
                        style: t.body.copyWith(
                          fontWeight:
                              i == at.weekday - 1 ? FontWeight.w700 : null,
                          color:
                              i == at.weekday - 1
                                  ? t.textPrimary
                                  : t.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _offer(BuildContext context, String text) {
    final accent = detailAccent(context, category);
    return _section(
      context,
      'Current offer',
      Container(
        padding: const EdgeInsets.all(LivoraTokens.space16),
        decoration: BoxDecoration(
          color: CategoryStyle.of(category).tint(context),
          borderRadius: BorderRadius.circular(LivoraTokens.radiusCard),
          border: Border.all(color: accent.withValues(alpha: 0.4)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.local_offer_outlined, size: 22, color: accent),
            const SizedBox(width: LivoraTokens.space12),
            Expanded(child: Text(text, style: context.tokens.row)),
          ],
        ),
      ),
    );
  }

  Widget _roomTypes(BuildContext context, List<String> unpriced) {
    final t = context.tokens;
    final options = pricedSharing(data);
    if (options.isEmpty) {
      return _group(context, 'Rooms', [
        if (view.price != null) ('Price', view.price!),
        if (unpriced.isNotEmpty) ('Room types', unpriced.join(', ')),
      ]);
    }
    final accent = detailAccent(context, category);
    final lowest = options.map((o) => o.$2).reduce((a, b) => b < a ? b : a);
    final oneLowest =
        options.length > 1 && options.where((o) => o.$2 == lowest).length == 1;
    return _section(
      context,
      'Rooms and rates',
      note: 'Per person, per month',
      Material(
        color: t.surface,
        clipBehavior: Clip.antiAlias,
        borderRadius: BorderRadius.circular(LivoraTokens.radiusCard),
        child: Column(
          children: [
            for (final (i, (type, price)) in options.indexed) ...[
              if (i > 0)
                Divider(
                  height: 1,
                  thickness: 1,
                  indent: LivoraTokens.space16,
                  color: t.border,
                ),
              Semantics(
                inMutuallyExclusiveGroup: true,
                checked: type.id == sharing,
                child: InkWell(
                  onTap: onSharing == null ? null : () => onSharing!(type.id),
                  child: Padding(
                    padding: const EdgeInsets.all(LivoraTokens.space16),
                    child: Row(
                      children: [
                        Icon(
                          type.id == sharing
                              ? Icons.radio_button_checked
                              : Icons.radio_button_off,
                          size: 22,
                          color: type.id == sharing ? accent : t.textSecondary,
                        ),
                        const SizedBox(width: LivoraTokens.space12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(type.label, style: t.row),
                              if (oneLowest && price == lowest)
                                Text(
                                  'Lowest rate here',
                                  style: t.caption.copyWith(color: accent),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(width: LivoraTokens.space8),
                        Text(
                          rupees(price),
                          style: t.row.copyWith(fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _amenities(
    BuildContext context,
    List<String> names, {
    String title = 'Amenities',
  }) {
    if (names.isEmpty) return const SizedBox.shrink();
    final t = context.tokens;
    final columns = MediaQuery.textScalerOf(context).scale(1) > 1.4 ? 1 : 2;
    Widget one(String name) => Row(
      children: [
        Icon(
          _amenityIcons[canonicalAmenity(name)] ?? Icons.check,
          size: 22,
          color: t.textSecondary,
        ),
        const SizedBox(width: 11),
        Expanded(child: Text(name, style: t.row)),
      ],
    );
    return _section(
      context,
      title,
      LvCard(
        child: Column(
          children: [
            for (var i = 0; i < names.length; i += columns)
              Padding(
                padding: EdgeInsets.only(top: i == 0 ? 0 : 20),
                child: Row(
                  children: [
                    for (var c = i; c < i + columns; c++)
                      Expanded(
                        child:
                            c < names.length ? one(names[c]) : const SizedBox(),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _pills(BuildContext context, String title, List<String> names) {
    if (names.isEmpty) return const SizedBox.shrink();
    final t = context.tokens;
    return _section(
      context,
      title,
      Wrap(
        spacing: LivoraTokens.space8,
        runSpacing: LivoraTokens.space8,
        children: [
          for (final name in names)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 9),
              decoration: BoxDecoration(
                color: t.surface,
                borderRadius: BorderRadius.circular(LivoraTokens.radiusPill),
              ),
              child: Text(name, style: t.body),
            ),
        ],
      ),
    );
  }

  Widget _text(BuildContext context, String title, String text) => _section(
    context,
    title,
    LvCard(child: Text(text, style: context.tokens.row.copyWith(height: 1.45))),
  );

  Widget _owner(BuildContext context) {
    final t = context.tokens;
    return _section(
      context,
      switch (category) {
        'hostel' => 'Managed by',
        'service' => 'Run by',
        _ => 'Listed by',
      },
      LvCard(
        child: Row(
          children: [
            PersonAvatar(url: null, name: view.ownerName, size: 50),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                view.ownerName,
                style: t.row.copyWith(fontWeight: FontWeight.w600),
              ),
            ),
            if (view.ownerId.isNotEmpty)
              VerificationBadge(userId: view.ownerId, showLabel: true),
          ],
        ),
      ),
    );
  }
}
