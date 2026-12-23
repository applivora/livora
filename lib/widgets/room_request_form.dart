import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:buddy/config/age.dart';
import 'package:buddy/config/livora_tokens.dart';
import 'package:buddy/models/move_in.dart';
import 'package:buddy/screens/details/flatmate_details.dart';
import 'package:buddy/services/age_service.dart';
import 'package:buddy/services/user_repository.dart';
import 'package:buddy/services/vibe_profile_service.dart';
import 'package:buddy/utils/user_utils.dart';
import 'package:buddy/widgets/forms/listing_form.dart';
import 'package:buddy/widgets/forms/photo_field.dart';
import 'package:buddy/widgets/livora/lv_money_field.dart';

/// Flatmate request: what you want, then a little about you.
class RoomRequestForm extends StatefulWidget {
  const RoomRequestForm({super.key});

  @override
  State<RoomRequestForm> createState() => _RoomRequestFormState();
}

class _RoomRequestFormState extends ListingFormState<RoomRequestForm> {
  @override
  String get type => 'flatmate';
  @override
  String get planService => 'room_request';
  @override
  int get maxPhotos => 1;

  int? get _age => int.tryParse(answers.trimmed('age'));
  bool get _minor => _age != null && isMinorAge(_age!);

  /// Posts by 16-17s carry no phone number.
  @override
  bool get showPhone => !_minor;

  @override
  Future<void> prefill() async {
    final data = await UserRepository().getCurrentUserData();
    final prefs = data?['prefs'];
    if (prefs is Map) {
      final area = prefs['area'];
      if (area is Map && '${area['label'] ?? ''}'.isNotEmpty) {
        text('location').text = '${area['label']}';
        answers['lat'] = area['lat'];
        answers['lng'] = area['lng'];
        answers['pinFor'] = '${area['label']}';
      }
      if (prefs['budgetMin'] case final int v) {
        text('min').text = formatIndian(v);
      }
      if (prefs['budgetMax'] case final int v) {
        text('max').text = formatIndian(v);
      }
      if (moveInLabels.containsKey(prefs['moveIn'])) {
        answers['moveIn'] = prefs['moveIn'];
      }
      answers['occupation'] = switch (prefs['persona']) {
        'student' => 'Student',
        'working' => 'Working Professional',
        _ => null,
      };
    }
    final age = await AgeService.age();
    if (age != null) text('age').text = '$age';
    answers['tags'] = await VibeProfileService().myTags();
  }

  @override
  List<FormStep> get steps => [
    FormStep(
      title: 'What you want',
      validate: () {
        final min = answers.amount('min') ?? 0;
        final max = answers.amount('max') ?? 0;
        return {
          ...validatePlace(withPin: false),
          if (min <= 0) 'min': 'Add a minimum',
          if (max <= 0) 'max': 'Add a maximum',
          if (min > 0 && max > 0 && max < min) 'max': 'Lower than the minimum',
          if (answers.string('moveIn') == null) 'moveIn': 'Pick when',
          if (answers.string('moveIn') == 'date' &&
              answers.date('moveInDate') == null)
            'moveIn': 'Pick a date',
          if (answers.string('roomType') == null) 'roomType': 'Pick one',
        };
      },
      build:
          () => [
            placeField('Area, college or office', withPin: false),
            ListingFormState.gap,
            heading('Monthly budget'),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: money('min', 'From')),
                const SizedBox(width: LivoraTokens.space12),
                Expanded(child: money('max', 'Up to')),
              ],
            ),
            ListingFormState.gap,
            choice('moveIn', 'Moving in', const {
              ...moveInLabels,
              'date': 'Pick a date',
            }),
            if (answers.string('moveIn') == 'date')
              dateField('moveInDate', 'Move-in date'),
            ListingFormState.gap,
            choice('roomType', 'Room', const {
              'Private': 'Private',
              'Shared': 'Shared',
            }),
          ],
    ),
    FormStep(
      title: 'About you',
      validate:
          () => {
            if (_age == null || _age! < kMinFlatmateAge || _age! > 100)
              'age': 'You need to be $kMinFlatmateAge or older',
            if (answers.string('gender') == null) 'gender': 'Pick one',
            if (answers.string('flatmateGender') == null)
              'flatmateGender': 'Pick one',
          },
      build:
          () => [
            PhotoField(
              photos: photos,
              title: 'Your photo (optional)',
              helper: 'People reply more when they can see who is asking.',
            ),
            ListingFormState.gap,
            input(
              'age',
              'Age',
              digits: true,
              helper: 'Under 18? Your exact age and phone stay hidden.',
            ),
            ListingFormState.gap,
            choice('gender', 'You are', const {
              'Male': 'A man',
              'Female': 'A woman',
              'Other': 'Other',
            }),
            ListingFormState.gap,
            choice('occupation', 'You are mostly', const {
              'Student': 'Studying',
              'Working Professional': 'Working',
            }),
            ListingFormState.gap,
            choice('flatmateGender', 'Looking to live with', const {
              'Male Only': 'Men',
              'Female Only': 'Women',
              'Mixed': 'Anyone',
            }),
            ListingFormState.gap,
            input(
              'bio',
              'One line about you (optional)',
              helper: 'Such as "I make great chai and…"',
              maxLines: 2,
              maxLength: 160,
            ),
            if (answers.list('tags').isNotEmpty) ...[
              heading('From your Vibe Check'),
              Text(
                answers.list('tags').join(' · '),
                style: context.tokens.body,
              ),
            ],
          ],
    ),
  ];

  @override
  Future<Map<String, dynamic>> listingFields() async {
    final min = answers.amount('min')!;
    final max = answers.amount('max')!;
    final age = _age!;
    final area = answers.trimmed('location').split(',').first.trim();
    final moveIn = answers.string('moveIn');
    final date = switch (moveIn) {
      'now' => DateUtils.dateOnly(DateTime.now()),
      'date' => answers.date('moveInDate'),
      _ => null,
    };
    final photo = photos.urls.isEmpty ? null : photos.urls.first;
    final bio = answers.trimmed('bio');
    final tags = answers.list('tags');
    try {
      await AgeService.setAge(age);
    } catch (e) {
      debugPrint('Could not save age: $e'); // Never stops someone posting
    }
    return {
      'title': 'Looking for a flatmate near $area',
      'description':
          bio.isNotEmpty
              ? bio
              : 'Budget ₹${formatIndian(min)} to ₹${formatIndian(max)} a month.',
      'name': await UserUtils.getCurrentUsername(),
      'email': FirebaseAuth.instance.currentUser?.email ?? '',
      if (!_minor) 'phone': phone,
      if (!_minor) 'age': age,
      if (_minor) 'ageGroup': '16-17',
      'gender': answers.string('gender'),
      if (answers.string('occupation') case final value?) 'occupation': value,
      'preferredFlatmateGender': answers.string('flatmateGender'),
      'budget': '$min',
      'rent': min,
      'price': min,
      'budgetMin': min,
      'budgetMax': max,
      'roomType': answers.string('roomType'),
      if (moveIn != 'date') 'moveIn': moveIn,
      if (date != null) 'moveInDate': date.toIso8601String(),
      if (bio.isNotEmpty) 'bio': bio,
      if (tags.isNotEmpty) 'lifestyle': tags,
      if (photo != null) 'profilePhoto': photo,
      if (photo != null) 'profilePhotoUrl': photo,
    };
  }

  @override
  Widget preview(Map<String, dynamic> data) =>
      FlatmateDetailsPage(flatmateData: data, isPreview: true);
}
