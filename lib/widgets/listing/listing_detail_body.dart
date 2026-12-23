import 'package:flutter/material.dart';
import 'package:buddy/config/category_style.dart';
import 'package:buddy/config/livora_tokens.dart';
import 'package:buddy/models/listing_view.dart';
import 'package:buddy/models/sharing_types.dart';
import 'package:buddy/widgets/common/verification_badge.dart';
import 'package:buddy/widgets/listing/listing_card.dart' show PriceText;
import 'package:buddy/widgets/listing/listing_photo.dart';
import 'package:buddy/widgets/livora/lv_section.dart';

const _factIcons = {
  'Room': Icons.bed_outlined,
  'Flat size': Icons.square_foot,
  'Furnishing': Icons.chair_outlined,
  'Washroom': Icons.shower_outlined,
  'Living there now': Icons.group_outlined,
  'Most people allowed': Icons.groups_outlined,
  'Number of flatmates': Icons.groups_outlined,
  'Looking for': Icons.person_search_outlined,
  'Living with': Icons.person_search_outlined,
  'Current flatmates': Icons.group_outlined,
  'Suits': Icons.work_outline,
  'Mostly': Icons.work_outline,
  'Food': Icons.restaurant_outlined,
  'Meals': Icons.restaurant_outlined,
  'Cuisine': Icons.ramen_dining_outlined,
  'Smoking': Icons.smoking_rooms_outlined,
  'Drinking': Icons.local_bar_outlined,
  'Guests': Icons.emoji_people_outlined,
  'For': Icons.wc_outlined,
  'Gender': Icons.wc_outlined,
  'Curfew': Icons.nightlight_outlined,
  'Landmark': Icons.assistant_photo_outlined,
  'Minimum stay': Icons.event_available_outlined,
  'Notice period': Icons.event_busy_outlined,
  'Age': Icons.cake_outlined,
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

/// Everything under the photos. Each kind of listing leads with what matters
/// most for it: move-in cost, room types, opening hours or the person.
class ListingDetailBody extends StatelessWidget {
  final String category;
  final Map<String, dynamic> data;
  final ListingView view;

  /// Chosen PG room type.
  final String? sharing;
  final ValueChanged<String>? onSharing;
  final VoidCallback? onMap;

  /// Placed after the lead block, such as a vibe match.
  final Widget? extra;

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
    this.extra,
    this.now,
  });

  CategoryStyle get _style => CategoryStyle.of(category);

  @override
  Widget build(BuildContext context) {
    final lead = switch (category) {
      'hostel' => _roomTypes(context),
      'service' => _hours(context),
      'flatmate' => null,
      _ => _moveInCost(context),
    };
    const shownAbove = {'Hours', 'Weekly off', 'Age', 'Mostly'};
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (category == 'flatmate') _person(context) else _heading(context),
        if (lead != null) ...[
          const SizedBox(height: LivoraTokens.space16),
          lead,
        ],
        if (extra != null) ...[
          const SizedBox(height: LivoraTokens.space16),
          extra!,
        ],
        for (final section in view.sections)
          if (!(category == 'hostel' &&
              section.title.startsWith('Rooms,') &&
              pricedSharing(data).isNotEmpty))
            _section(context, section, [
              for (final row in section.rows)
                if ((category != 'service' && category != 'flatmate') ||
                    !shownAbove.contains(row.$1))
                  row,
              if (category == 'hostel' && section.title == 'Good to know')
                for (final row in view.highlights)
                  if (row.$1 != 'Starting at') row,
            ]),
        if (category != 'flatmate' && view.ownerName.isNotEmpty)
          _owner(context),
      ],
    );
  }

  Widget _pill(
    BuildContext context,
    String text,
    Color color, [
    IconData? icon,
  ]) => Container(
    padding: const EdgeInsets.symmetric(
      horizontal: LivoraTokens.space8,
      vertical: LivoraTokens.space4,
    ),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(LivoraTokens.space8),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[
          Icon(icon, size: 16, color: color),
          const SizedBox(width: LivoraTokens.space4),
        ],
        Flexible(
          child: Text(
            text,
            style: context.tokens.label.copyWith(
              color: color,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    ),
  );

  Widget _heading(BuildContext context) {
    final t = context.tokens;
    final accent = _style.accent(context);
    final kind = switch (category) {
      'hostel' || 'service' => view.tags.firstOrNull,
      _ => 'Room',
    };
    final noBrokerage = category == 'room' && asNumber(data['brokerage']) == 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: LivoraTokens.space8,
          runSpacing: LivoraTokens.space8,
          children: [
            if (kind != null)
              _pill(
                context,
                kind,
                accent,
                category == 'service'
                    ? serviceIcon('${data['serviceType']}')
                    : _style.icon,
              ),
            if (view.availability != null)
              _pill(context, view.availability!, t.success),
            if (noBrokerage) _pill(context, 'No brokerage', t.success),
          ],
        ),
        const SizedBox(height: LivoraTokens.space12),
        Semantics(header: true, child: Text(view.title, style: t.title)),
        if (view.location.isNotEmpty)
          Row(
            children: [
              Expanded(
                child: Text(
                  view.location,
                  style: t.body.copyWith(color: t.textSecondary),
                ),
              ),
              if (onMap != null)
                TextButton.icon(
                  onPressed: onMap,
                  icon: const Icon(Icons.map_outlined, size: 20),
                  label: const Text('Map'),
                  style: TextButton.styleFrom(
                    foregroundColor: accent,
                    padding: const EdgeInsets.only(left: LivoraTokens.space12),
                    minimumSize: const Size(0, LivoraTokens.minTouch),
                  ),
                ),
            ],
          ),
      ],
    );
  }

  /// Tinted block that carries the main facts.
  Widget _lead(BuildContext context, List<Widget> children) => Container(
    padding: const EdgeInsets.all(LivoraTokens.space16),
    decoration: BoxDecoration(
      color: _style.tint(context),
      borderRadius: BorderRadius.circular(LivoraTokens.radiusCard),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    ),
  );

  Widget _moveInCost(BuildContext context) {
    final t = context.tokens;
    final rent = asNumber(data['rent'] ?? data['price']);
    final deposit = asNumber(data['deposit']);
    final brokerage = asNumber(data['brokerage']);
    Widget row(String label, String value, TextStyle style) => MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: Text(label, style: style)),
            const SizedBox(width: LivoraTokens.space12),
            Text(value, style: style),
          ],
        ),
      ),
    );
    return _lead(context, [
      PriceText(view.price ?? 'Ask for rent', style: t.display),
      if (rent != null && deposit != null) ...[
        Divider(height: LivoraTokens.space24, color: t.border),
        row('First month', rupees(rent), t.body),
        row('Deposit', deposit == 0 ? 'None' : rupees(deposit), t.body),
        if (brokerage != null)
          row('Brokerage', brokerage == 0 ? 'None' : rupees(brokerage), t.body),
        const SizedBox(height: LivoraTokens.space4),
        row(
          brokerage == null ? 'To move in, before any brokerage' : 'To move in',
          rupees(rent + deposit + (brokerage ?? 0)),
          t.heading,
        ),
      ],
    ]);
  }

  Widget _roomTypes(BuildContext context) {
    final t = context.tokens;
    final accent = _style.accent(context);
    final options = pricedSharing(data);
    if (options.isEmpty) {
      return _lead(context, [
        PriceText(view.price ?? 'Ask for price', style: t.display),
      ]);
    }
    return _lead(context, [
      Semantics(
        header: true,
        child: Text('Choose your room', style: t.section),
      ),
      Text('Per person, per month', style: t.label),
      const SizedBox(height: LivoraTokens.space8),
      for (final (type, price) in options)
        Padding(
          padding: const EdgeInsets.only(top: LivoraTokens.space8),
          child: Semantics(
            inMutuallyExclusiveGroup: true,
            checked: type.id == sharing,
            child: Material(
              color: t.surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(LivoraTokens.radiusInput),
                side: BorderSide(
                  color: type.id == sharing ? accent : t.border,
                  width: type.id == sharing ? 2 : 1,
                ),
              ),
              child: InkWell(
                onTap: onSharing == null ? null : () => onSharing!(type.id),
                borderRadius: BorderRadius.circular(LivoraTokens.radiusInput),
                child: Padding(
                  padding: const EdgeInsets.all(LivoraTokens.space12),
                  child: Row(
                    children: [
                      Icon(
                        type.id == sharing
                            ? Icons.radio_button_checked
                            : Icons.radio_button_off,
                        color: type.id == sharing ? accent : t.textSecondary,
                      ),
                      const SizedBox(width: LivoraTokens.space12),
                      Expanded(child: Text(type.label, style: t.body)),
                      const SizedBox(width: LivoraTokens.space8),
                      Text(rupees(price), style: t.heading),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
    ]);
  }

  Widget _hours(BuildContext context) {
    final t = context.tokens;
    final status = openStatus(data, now ?? DateTime.now());
    final hours = serviceHours(data);
    final off = '${data['offDay'] ?? ''}';
    return _lead(context, [
      if (status != null) ...[
        Row(
          children: [
            Icon(
              Icons.circle,
              size: 12,
              color: status.open ? t.success : t.danger,
            ),
            const SizedBox(width: LivoraTokens.space8),
            Expanded(
              child: Text(
                status.text,
                style: t.heading.copyWith(
                  color: status.open ? t.success : t.danger,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: LivoraTokens.space8),
      ],
      PriceText(view.price ?? 'Ask for price', style: t.display),
      if (hours != null || off.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: LivoraTokens.space4),
          child: Text(
            [
              if (hours != null) hours,
              if (off == 'None')
                'open every day'
              else if (off.isNotEmpty)
                'closed on $off',
            ].join(', '),
            style: t.body.copyWith(color: t.textSecondary),
          ),
        ),
    ]);
  }

  Widget _person(BuildContext context) {
    final t = context.tokens;
    final moveIn = flatmateMoveIn(data);
    final about = view.tags.where((tag) => tag != moveIn).join(' · ');
    return _lead(context, [
      Center(
        child: PersonAvatar(
          url: view.photos.firstOrNull,
          name: view.title,
          size: 104,
          color: _style.fill,
        ),
      ),
      const SizedBox(height: LivoraTokens.space12),
      Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Flexible(
            child: Semantics(
              header: true,
              child: Text(
                view.title,
                style: t.title,
                textAlign: TextAlign.center,
              ),
            ),
          ),
          if (view.ownerId.isNotEmpty) ...[
            const SizedBox(width: LivoraTokens.space4),
            VerificationBadge(userId: view.ownerId, size: 20),
          ],
        ],
      ),
      if (about.isNotEmpty)
        Text(about, style: t.body, textAlign: TextAlign.center),
      if (view.location.isNotEmpty)
        Text(
          'Looking in ${view.location}',
          style: t.body.copyWith(color: t.textSecondary),
          textAlign: TextAlign.center,
        ),
      if (view.highlights.isNotEmpty) ...[
        const SizedBox(height: LivoraTokens.space16),
        _pairs(context, [
          for (final (label, value) in view.highlights)
            _fact(
              context,
              label == 'Moving in'
                  ? Icons.event_outlined
                  : Icons.currency_rupee,
              label,
              value,
            ),
        ]),
      ],
    ]);
  }

  /// Two equal columns, or one when the text is large.
  Widget _pairs(BuildContext context, List<Widget> items) {
    final columns = MediaQuery.textScalerOf(context).scale(1) > 1.4 ? 1 : 2;
    return Column(
      children: [
        for (var i = 0; i < items.length; i += columns)
          Padding(
            padding: EdgeInsets.only(top: i == 0 ? 0 : LivoraTokens.space16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var c = i; c < i + columns; c++) ...[
                  if (c > i) const SizedBox(width: LivoraTokens.space12),
                  Expanded(
                    child: c < items.length ? items[c] : const SizedBox(),
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }

  Widget _fact(
    BuildContext context,
    IconData icon,
    String label,
    String value,
  ) {
    final t = context.tokens;
    return MergeSemantics(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LvIconBox(icon, color: _style.accent(context), size: 40),
          const SizedBox(width: LivoraTokens.space12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: t.label),
                Text(
                  value,
                  style: t.body.copyWith(fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _section(
    BuildContext context,
    DetailSection section,
    List<(String, String)> rows,
  ) {
    final t = context.tokens;
    if (rows.isEmpty && section.chips.isEmpty && section.text.isEmpty) {
      return const SizedBox.shrink();
    }
    return LvSection(
      title: section.title,
      child:
          section.text.isNotEmpty
              ? Text(section.text, style: t.body)
              : LvCard(
                child: _pairs(
                  context,
                  rows.isNotEmpty
                      ? [
                        for (final (label, value) in rows)
                          _fact(
                            context,
                            _factIcons[label] ?? Icons.info_outline,
                            label,
                            value,
                          ),
                      ]
                      : [
                        for (final chip in section.chips)
                          Row(
                            children: [
                              Icon(
                                _amenityIcons[chip] ?? Icons.check,
                                size: 22,
                                color: _style.accent(context),
                              ),
                              const SizedBox(width: LivoraTokens.space12),
                              Expanded(child: Text(chip, style: t.body)),
                            ],
                          ),
                      ],
                ),
              ),
    );
  }

  Widget _owner(BuildContext context) {
    final t = context.tokens;
    return Padding(
      padding: const EdgeInsets.only(top: LivoraTokens.space24),
      child: LvCard(
        child: Row(
          children: [
            PersonAvatar(
              url: null,
              name: view.ownerName,
              size: 44,
              color: _style.fill,
            ),
            const SizedBox(width: LivoraTokens.space12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Listed by', style: t.label),
                  Row(
                    children: [
                      Flexible(child: Text(view.ownerName, style: t.heading)),
                      if (view.ownerId.isNotEmpty) ...[
                        const SizedBox(width: LivoraTokens.space4),
                        VerificationBadge(userId: view.ownerId),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
