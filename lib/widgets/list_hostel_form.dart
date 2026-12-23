import 'package:flutter/material.dart';
import 'package:buddy/config/livora_tokens.dart';
import 'package:buddy/models/amenities.dart';
import 'package:buddy/models/sharing_types.dart';
import 'package:buddy/screens/details/hostelpg_details.dart';
import 'package:buddy/utils/user_utils.dart';
import 'package:buddy/widgets/forms/listing_form.dart';
import 'package:buddy/widgets/forms/photo_field.dart';

/// List a PG or hostel, priced by sharing type.
class ListHostelForm extends StatefulWidget {
  const ListHostelForm({super.key});

  @override
  State<ListHostelForm> createState() => _ListHostelFormState();
}

class _ListHostelFormState extends ListingFormState<ListHostelForm> {
  @override
  String get type => 'hostel';
  @override
  String get planService => 'list_hostelpg';
  @override
  int get maxPhotos => 10;

  @override
  Future<void> prefill() async => answers['kind'] = 'PG';

  List<SharingType> get _offered =>
      sharingTypes.where((s) => answers.flag('has_${s.id}')).toList();

  @override
  List<FormStep> get steps => [
    FormStep(
      title: 'The basics',
      validate:
          () => {
            if (answers.string('kind') == null) 'kind': 'Pick one',
            if (answers.trimmed('name').isEmpty) 'name': 'Add the name',
            ...validatePlace(),
            if (answers.string('for') == null) 'for': 'Pick who it is for',
          },
      build:
          () => [
            choice('kind', 'What is it?', const {
              'PG': 'PG',
              'Hostel': 'Hostel',
            }),
            const SizedBox(height: LivoraTokens.space12),
            input('name', 'Name', maxLength: 100),
            placeField('Address'),
            ListingFormState.gap,
            choice('for', 'Who is it for?', const {
              'Male': 'Men',
              'Female': 'Women',
              'Any': 'Anyone',
            }),
          ],
    ),
    FormStep(
      title: 'Rooms and price',
      subtitle: 'Monthly price per person.',
      validate:
          () => {
            if (_offered.isEmpty) 'sharing': 'Switch on at least one',
            for (final s in _offered)
              if ((answers.amount('price_${s.id}') ?? 0) <= 0)
                'price_${s.id}': 'Add the price',
          },
      build:
          () => [
            for (final s in sharingTypes) ...[
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(s.label),
                value: answers.flag('has_${s.id}'),
                onChanged: (v) => edit(() => answers['has_${s.id}'] = v),
              ),
              if (answers.flag('has_${s.id}'))
                money('price_${s.id}', 'Per person, per month'),
            ],
            errorLine('sharing'),
          ],
    ),
    FormStep(
      title: "What's included",
      validate:
          () => {if (answers.string('meals') == null) 'meals': 'Pick one'},
      build:
          () => [
            choice('meals', 'Meals', const {
              'Not Provided': 'None',
              'Veg': 'Veg',
              'Both': 'Veg and non-veg',
            }),
            ListingFormState.gap,
            multiChoice('amenities', 'Amenities', {
              for (final a in pgAmenities) a: a,
            }),
            ListingFormState.gap,
            timeField('curfew', 'Curfew, if any'),
            input('minimumStay', 'Minimum stay, if any', maxLength: 40),
            input('notice', 'Notice period (optional)', maxLength: 40),
          ],
    ),
    FormStep(
      title: 'Photos and a note',
      validate:
          () => {
            if (photos.urls.length < 3 && !photos.uploading)
              'photos': 'Add at least 3 photos',
          },
      build:
          () => [
            PhotoField(
              photos: photos,
              title: 'Photos',
              helper: 'At least 3. Rooms, washroom and common areas work well.',
              error: errors['photos'],
            ),
            ListingFormState.gap,
            input(
              'note',
              'Anything else? (optional)',
              helper: 'Offers, food timings, what is nearby',
              maxLines: 4,
              maxLength: 1000,
            ),
          ],
    ),
  ];

  @override
  Future<Map<String, dynamic>> listingFields() async {
    final curfew = answers.time('curfew')?.format(context);
    final prices = {
      for (final s in _offered) s.id: answers.amount('price_${s.id}')!,
    };
    final lowest = prices.values.reduce((a, b) => a < b ? a : b);
    final kind = answers.string('kind')!;
    final audience = switch (answers.string('for')) {
      'Male' => ' for men',
      'Female' => ' for women',
      _ => '',
    };
    final area = answers.trimmed('location').split(',').first.trim();
    final note = answers.trimmed('note');
    return {
      'title': answers.trimmed('name'),
      'description': note.isEmpty ? '$kind$audience in $area.' : note,
      'address': answers.trimmed('location'),
      'hostelType': kind,
      'hostelFor': answers.string('for'),
      'startingAt': lowest,
      'rent': lowest,
      'sharingPrices': prices,
      'roomTypes': {for (final s in _offered) s.roomTypeKey: true},
      'facilities': {for (final a in answers.list('amenities')) a: true},
      'foodType': answers.string('meals'),
      'hasEntryTimings': curfew != null,
      if (curfew != null) 'entryTime': curfew,
      if (answers.trimmed('minimumStay').isNotEmpty)
        'minimumStay': answers.trimmed('minimumStay'),
      if (answers.trimmed('notice').isNotEmpty)
        'noticePeriod': answers.trimmed('notice'),
      'uploadedPhotos': {
        for (final (i, url) in photos.urls.indexed)
          'Photo ${'${i + 1}'.padLeft(2, '0')}': url,
      },
      'contactPerson': await UserUtils.getCurrentUsername(),
      'contact': phone,
      'sharePhoneNumber': phone.isNotEmpty,
    };
  }

  @override
  Widget preview(Map<String, dynamic> data) =>
      HostelDetailsScreen(propertyId: '', previewData: data);
}
