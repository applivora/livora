import 'package:flutter/material.dart';
import 'package:buddy/models/amenities.dart';
import 'package:buddy/screens/details/property_details.dart';
import 'package:buddy/utils/user_utils.dart';
import 'package:buddy/widgets/forms/listing_form.dart';
import 'package:buddy/widgets/forms/photo_field.dart';

/// List a room: the place, the deal, and optional details.
class ListRoomForm extends StatefulWidget {
  const ListRoomForm({super.key});

  @override
  State<ListRoomForm> createState() => _ListRoomFormState();
}

class _ListRoomFormState extends ListingFormState<ListRoomForm> {
  @override
  String get type => 'room';
  @override
  String get planService => 'list_room';
  @override
  int get maxPhotos => 8;

  @override
  Future<void> prefill() async {
    answers['availableFrom'] =
        DateUtils.dateOnly(DateTime.now()).toIso8601String();
    answers['noBrokerage'] = true;
  }

  @override
  List<FormStep> get steps => [
    FormStep(
      title: 'The place',
      validate:
          () => {
            ...validatePlace(),
            if (answers.string('roomType') == null) 'roomType': 'Pick one',
            if (answers.string('flatSize') == null)
              'flatSize': 'Pick the flat size',
            if (photos.urls.length < 2 && !photos.uploading)
              'photos': 'Add at least 2 photos',
          },
      build:
          () => [
            placeField('Address or area'),
            ListingFormState.gap,
            choice('roomType', 'Room', const {
              'Private': 'Private room',
              'Shared Room': 'Shared room',
            }),
            ListingFormState.gap,
            choice('flatSize', 'Flat size', const {
              '1RK': '1 RK',
              '1BHK': '1 BHK',
              '2BHK': '2 BHK',
              '3BHK': '3 BHK',
              '4+ BHK': '4+ BHK',
            }),
            ListingFormState.gap,
            PhotoField(
              photos: photos,
              title: 'Photos',
              helper: 'At least 2. Four or more gets more replies.',
              error: errors['photos'],
            ),
          ],
    ),
    FormStep(
      title: 'The deal',
      validate:
          () => {
            if ((answers.amount('rent') ?? 0) <= 0) 'rent': 'Add the rent',
            if (answers.string('depositMonths') == null)
              'depositMonths': 'Pick the deposit',
            if (answers.string('depositMonths') == 'custom' &&
                answers.amount('deposit') == null)
              'deposit': 'Add the deposit',
            if (!answers.flag('noBrokerage') &&
                (answers.amount('brokerage') ?? 0) <= 0)
              'brokerage': 'Add the brokerage, or switch it off',
            if (answers.string('for') == null) 'for': 'Pick who it is for',
            if (answers.string('furnishing') == null)
              'furnishing': 'Pick the furnishing',
          },
      build:
          () => [
            money('rent', 'Rent per person, per month'),
            ListingFormState.gap,
            choice('depositMonths', 'Deposit', const {
              '0': 'None',
              '1': '1 month',
              '2': '2 months',
              '3': '3 months',
              'custom': 'Other',
            }),
            if (answers.string('depositMonths') == 'custom')
              money('deposit', 'Deposit amount'),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('No brokerage'),
              value: answers.flag('noBrokerage'),
              onChanged: (v) => edit(() => answers['noBrokerage'] = v),
            ),
            if (!answers.flag('noBrokerage')) money('brokerage', 'Brokerage'),
            dateField('availableFrom', 'Available from'),
            ListingFormState.gap,
            choice('for', 'Who is it for?', const {
              'men': 'Men',
              'women': 'Women',
              'anyone': 'Anyone',
            }),
            ListingFormState.gap,
            choice('furnishing', 'Furnishing', const {
              'Furnished': 'Furnished',
              'Semi-furnished': 'Semi-furnished',
              'Unfurnished': 'Unfurnished',
            }),
          ],
    ),
    FormStep(
      title: 'Nice to know',
      subtitle: 'All optional.',
      validate: () => {},
      build:
          () => [
            multiChoice('amenities', 'What it has', {
              for (final a in roomAmenities) a: a,
            }),
            ListingFormState.gap,
            multiChoice('rules', 'House rules', const {
              'veg': '🥦 Veg only',
              'smoke': '🚭 No smoking',
              'drink': '🙅 No drinking',
              'guests': '🎉 Guests welcome',
            }),
            ListingFormState.gap,
            choice('people', 'People living there now', const {
              '0': 'None',
              '1': '1',
              '2': '2',
              '3': '3',
              '4': '4 or more',
            }),
            ListingFormState.gap,
            choice('occupation', 'Best suited to', const {
              'Students Only': 'Students',
              'Working Only': 'Working people',
              'Mixed': 'Anyone',
            }),
          ],
    ),
  ];

  @override
  Future<Map<String, dynamic>> listingFields() async {
    final rent = answers.amount('rent')!;
    final months = int.tryParse(answers.string('depositMonths')!);
    final amenities = answers.list('amenities');
    final rules = answers.list('rules');
    final area = answers.trimmed('location').split(',').first.trim();
    final kind =
        answers.string('roomType') == 'Private' ? 'Private room' : 'Shared room';
    final size = answers.string('flatSize')!;
    final furnishing = answers.string('furnishing')!;
    final (composition, lookingFor) = switch (answers.string('for')) {
      'men' => ('Male Only', 'Male'),
      'women' => ('Female Only', 'Female'),
      _ => ('Mixed', 'Any'),
    };
    final title = '$kind in $size, $area';
    final people = answers.string('people');
    return {
      'title': title.length > 200 ? title.substring(0, 200) : title,
      'description': '$furnishing ${kind.toLowerCase()} in a $size in $area.',
      'name': await UserUtils.getCurrentUsername(),
      'rent': rent,
      'price': rent,
      'deposit': months == null ? answers.amount('deposit') : months * rent,
      'brokerage':
          answers.flag('noBrokerage') ? 0 : answers.amount('brokerage'),
      'availableFromDate': answers.string('availableFrom'),
      'roomType': answers.string('roomType'),
      'flatSize': size,
      'furnishing': furnishing,
      'genderComposition': composition,
      'lookingFor': lookingFor,
      'facilities': {for (final a in amenities) a: true},
      if (amenities.contains('Attached Washroom')) 'hasAttachedBathroom': true,
      if (people != null) 'currentFlatmates': int.parse(people),
      if (answers.string('occupation') case final value?) 'occupation': value,
      if (rules.contains('veg')) 'foodPreference': 'Veg',
      if (rules.contains('smoke')) 'smokingPolicy': 'Not Allowed',
      if (rules.contains('drink')) 'drinkingPolicy': 'Not Allowed',
      if (rules.contains('guests')) 'guestsPolicy': 'Allowed',
      'uploadedPhotos': {
        for (final (i, url) in photos.urls.indexed) 'Photo ${i + 1}': url,
      },
      'firstPhoto': photos.urls.first,
      'sharePhoneNumber': phone.isNotEmpty,
      'contact': phone,
    };
  }

  @override
  Widget preview(Map<String, dynamic> data) =>
      PropertyDetailsScreen(propertyId: '', previewData: data);
}
