import 'package:flutter/material.dart';
import 'package:buddy/models/service_types.dart';
import 'package:buddy/screens/details/service_details.dart';
import 'package:buddy/utils/user_utils.dart';
import 'package:buddy/widgets/forms/listing_form.dart';
import 'package:buddy/widgets/forms/photo_field.dart';
import 'package:buddy/widgets/livora/lv_option_card.dart';

/// List a local service such as a mess, laundry or library.
class ListServiceForm extends StatefulWidget {
  const ListServiceForm({super.key});

  @override
  State<ListServiceForm> createState() => _ListServiceFormState();
}

class _ListServiceFormState extends ListingFormState<ListServiceForm> {
  @override
  String get type => 'service';
  @override
  String get planService => 'list_service';
  @override
  int get maxPhotos => 5;

  ServiceKind? get _kind {
    for (final kind in serviceKinds) {
      if (kind.value == answers.string('kind')) return kind;
    }
    return null;
  }

  @override
  List<FormStep> get steps => [
    FormStep(
      title: 'What is it?',
      validate: () => {if (_kind == null) 'kind': 'Pick one'},
      build:
          () => [
            for (final kind in serviceKinds)
              LvOptionCard(
                emoji: kind.emoji,
                label: kind.label,
                selected: _kind == kind,
                onTap: () => edit(() => answers['kind'] = kind.value),
              ),
            errorLine('kind'),
          ],
    ),
    FormStep(
      title: 'The details',
      validate:
          () => {
            if (answers.trimmed('name').isEmpty) 'name': 'Add the name',
            ...validatePlace(),
            if ((answers.amount('price') ?? 0) <= 0) 'price': 'Add the price',
            if (answers.string('unit') == null) 'unit': 'Pick what it is for',
            if ((answers.time('opens') == null) !=
                (answers.time('closes') == null))
              'hours': 'Set both times, or neither',
            if (_kind?.value == 'Mess' && answers.string('food') == null)
              'food': 'Pick one',
          },
      build:
          () => [
            input('name', 'Name', maxLength: 100),
            placeField('Address'),
            ListingFormState.gap,
            money('price', 'Price'),
            choice('unit', 'Price is', {
              for (final e in priceUnits.entries)
                e.key: e.value[0].toUpperCase() + e.value.substring(1),
            }),
            ListingFormState.gap,
            heading('Hours (optional)'),
            timeField('opens', 'Opens'),
            timeField('closes', 'Closes'),
            errorLine('hours'),
            choice('offDay', 'Weekly off', const {
              'None': 'Open every day',
              'Monday': 'Mon',
              'Tuesday': 'Tue',
              'Wednesday': 'Wed',
              'Thursday': 'Thu',
              'Friday': 'Fri',
              'Saturday': 'Sat',
              'Sunday': 'Sun',
            }),
            if (_kind?.value == 'Mess') ...[
              ListingFormState.gap,
              choice('food', 'Food', const {
                'Veg': 'Veg',
                'Non-Veg': 'Non-veg',
                'Veg and Non-Veg': 'Both',
              }),
              ListingFormState.gap,
              multiChoice('meals', 'Meals served', const {
                'Breakfast': 'Breakfast',
                'Lunch': 'Lunch',
                'Dinner': 'Dinner',
              }),
            ],
            if (_kind?.extras.isNotEmpty ?? false) ...[
              ListingFormState.gap,
              multiChoice('extras', 'It has', _kind!.extras),
            ],
          ],
    ),
    FormStep(
      title: 'Photos and a note',
      validate:
          () => {
            if (photos.urls.isEmpty && !photos.uploading)
              'photos': 'Add at least 1 photo',
          },
      build:
          () => [
            PhotoField(
              photos: photos,
              title: 'Photos',
              helper: 'Up to 5. The first one is the cover.',
              error: errors['photos'],
            ),
            ListingFormState.gap,
            input(
              'note',
              'Anything else? (optional)',
              maxLines: 4,
              maxLength: 1000,
            ),
          ],
    ),
  ];

  @override
  Future<Map<String, dynamic>> listingFields() async {
    final kind = _kind!;
    final price = answers.amount('price')!;
    final name = answers.trimmed('name');
    final opens = answers.time('opens')?.format(context);
    final closes = answers.time('closes')?.format(context);
    final meals = answers.list('meals');
    // Chips left over from a different service type do not count
    final extras = answers.list('extras').where(kind.extras.containsKey);
    final area = answers.trimmed('location').split(',').first.trim();
    final note = answers.trimmed('note');
    return {
      'title': name,
      'serviceName': name,
      'serviceType': kind.value,
      'description': note.isEmpty ? '${kind.label} in $area.' : note,
      'price': price,
      'rent': price,
      'priceUnit': answers.string('unit'),
      // Older app versions read the price from these
      switch (kind.value) {
        'Café' => 'priceRange',
        'Other' => 'pricing',
        _ => 'charges',
      }: '$price',
      if (opens != null) 'openingTime': opens,
      if (closes != null) 'closingTime': closes,
      if (answers.string('offDay') case final day?) 'offDay': day,
      if (kind.value == 'Mess') ...{
        'foodType': answers.string('food'),
        if (meals.isNotEmpty) 'mealTimings': {for (final m in meals) m: true},
      },
      for (final extra in extras)
        if (extra == 'ac') 'acStatus': 'AC' else extra: true,
      'coverPhoto': photos.urls.first,
      'additionalPhotos': photos.urls.skip(1).toList(),
      'ownerName': await UserUtils.getCurrentUsername(),
      'contact': phone,
      // Services have always stored this as text, and lists sort by it
      'createdAt': DateTime.now().toIso8601String(),
    };
  }

  @override
  Widget preview(Map<String, dynamic> data) =>
      ServiceDetailsScreen(serviceId: '', previewData: data);
}
