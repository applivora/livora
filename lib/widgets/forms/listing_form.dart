import 'dart:async';
import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geoflutterfire2/geoflutterfire2.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart' show LatLng;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:buddy/api/map_location_picker.dart';
import 'package:buddy/config/launch_cities.dart';
import 'package:buddy/config/livora_tokens.dart';
import 'package:buddy/screens/payment/payment_success_page.dart';
import 'package:buddy/services/analytics_service.dart';
import 'package:buddy/services/contact_service.dart';
import 'package:buddy/services/free_listing_service.dart';
import 'package:buddy/services/listing_plans.dart';
import 'package:buddy/services/payment_service.dart';
import 'package:buddy/services/rate_limit_service.dart';
import 'package:buddy/utils/user_utils.dart';
import 'package:buddy/widgets/common/plan_selection_card.dart';
import 'package:buddy/widgets/forms/form_answers.dart';
import 'package:buddy/widgets/forms/photo_field.dart';
import 'package:buddy/widgets/livora/lv_button.dart';
import 'package:buddy/widgets/livora/lv_chip_group.dart';
import 'package:buddy/widgets/livora/lv_money_field.dart';
import 'package:buddy/widgets/livora/lv_step_scaffold.dart';
import 'package:buddy/widgets/location_autocomplete_field.dart';
import 'package:buddy/widgets/phone_code_sheet.dart';

class FormStep {
  final String title;
  final String? subtitle;

  /// Errors by field key; empty when the step is complete.
  final Map<String, String> Function() validate;
  final List<Widget> Function() build;

  const FormStep({
    required this.title,
    this.subtitle,
    required this.validate,
    required this.build,
  });
}

/// Shared behaviour of the four listing forms: steps, autosave, plan, preview
/// and payment. Subclasses describe their fields and the document they write.
abstract class ListingFormState<T extends StatefulWidget> extends State<T>
    with WidgetsBindingObserver {
  /// Payment and listing type: room, flatmate, hostel or service.
  String get type;

  /// Document in `plan_prices`.
  String get planService;
  int get maxPhotos;
  List<FormStep> get steps;

  /// Type-specific fields. Leave a field out rather than inventing a value.
  Future<Map<String, dynamic>> listingFields();
  Widget preview(Map<String, dynamic> data);

  /// Fill in what is already known about the user.
  Future<void> prefill() async {}

  bool get showPhone => true;

  final answers = FormAnswers();
  late final photos = PhotoUploads(max: maxPhotos);
  Map<String, String> errors = {};

  int _index = 0;
  bool _ready = false;
  bool _done = false;
  String _initial = '';
  Map<String, PlanPrice> _plans = {};
  bool _plansFailed = false;
  FreeListingOffer _free = const FreeListingOffer();

  String get _draftKey =>
      'draft_${type}_v1_${FirebaseAuth.instance.currentUser?.uid ?? ''}';
  bool get _onPlanStep => _index == steps.length;

  TextEditingController text(String key) => answers.text(key);

  // ---- lifecycle and autosave ----

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadPlans();
    _loadFreeOffer();
    _start();
  }

  Future<void> _start() async {
    try {
      final phone = await UserUtils.getCurrentUserPhone() ?? '';
      final digits = phone.replaceAll(RegExp(r'\D'), '');
      if (digits.length >= 10) {
        text('phone').text = digits.substring(digits.length - 10);
      }
      await prefill();
    } catch (e) {
      debugPrint('Could not prefill form: $e');
    }
    _initial = jsonEncode(answers.toJson());
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_draftKey);
    if (!mounted) return;
    setState(() => _ready = true);
    if (saved != null) await _offerDraft(saved);
  }

  Future<void> _offerDraft(String saved) async {
    final resume = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder:
          (context) => AlertDialog(
            title: const Text('Continue where you left off?'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Start again'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Continue'),
              ),
            ],
          ),
    );
    if (!mounted) return;
    if (resume != true) {
      await (await SharedPreferences.getInstance()).remove(_draftKey);
      return;
    }
    try {
      answers.restore(jsonDecode(saved) as Map<String, dynamic>);
      photos.restore(answers.list('photos'));
      setState(() => _index = (answers.number('step') ?? 0).clamp(0, steps.length));
    } catch (e) {
      debugPrint('Could not restore draft: $e');
    }
  }

  Future<void> _saveDraft() async {
    if (!_ready || _done) return;
    if (photos.urls.isNotEmpty || answers.list('photos').isNotEmpty) {
      answers['photos'] = photos.urls;
    }
    if (jsonEncode(answers.toJson()) == _initial) return;
    final json = jsonEncode({...answers.toJson(), 'step': _index});
    await (await SharedPreferences.getInstance()).setString(_draftKey, json);
  }

  Future<void> _clearDraft() async {
    _done = true;
    await (await SharedPreferences.getInstance()).remove(_draftKey);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) _saveDraft();
  }

  @override
  void deactivate() {
    _saveDraft();
    super.deactivate();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    answers.dispose();
    photos.dispose();
    super.dispose();
  }

  Future<void> _loadPlans() async {
    setState(() => _plansFailed = false);
    try {
      final plans = await ListingPlans.load(planService);
      if (!mounted) return;
      setState(() {
        _plans = plans;
        if (!plans.containsKey(_plan) && plans.isNotEmpty) {
          answers['plan'] = plans.keys.first;
        }
      });
    } catch (e) {
      debugPrint('Could not load plan prices: $e');
      if (mounted) setState(() => _plansFailed = true);
    }
  }

  Future<void> _loadFreeOffer() async {
    try {
      final offer = await FreeListingService.offer();
      if (mounted) setState(() => _free = offer);
    } catch (e) {
      debugPrint('Could not check the free listing: $e'); // Paying still works
    }
  }

  String get _plan => answers.string('plan') ?? '1Day';

  // ---- navigation ----

  /// Change an answer and rebuild.
  void edit(VoidCallback change) => setState(() {
    change();
    errors = {};
  });

  void _go(int index) {
    FocusScope.of(context).unfocus();
    setState(() {
      _index = index;
      errors = {};
    });
    _saveDraft();
    AnalyticsService.log('listing_step', {'type': type, 'step': index + 1});
  }

  Future<void> _next() async {
    final found = steps[_index].validate();
    if (found.isNotEmpty) {
      setState(() => errors = found);
      _say(found.values.first);
      return;
    }
    _go(_index + 1);
  }

  void _back() => _index == 0 ? Navigator.pop(context) : _go(_index - 1);

  void _say(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  // ---- posting ----

  Future<Map<String, dynamic>> _document(String listingId) async {
    final user = FirebaseAuth.instance.currentUser!;
    final lat = pin?.latitude;
    final lng = pin?.longitude;
    final location = text('location').text.trim();
    final now = DateTime.now();
    return {
      'userId': user.uid,
      'uid': user.uid,
      'type': type,
      'listingId': listingId,
      'location': location,
      'cityId': cityIdFor(location, lat, lng),
      'latitude': lat,
      'longitude': lng,
      if (lat != null && lng != null)
        'position': GeoFlutterFire().point(latitude: lat, longitude: lng).data,
      'createdAt': Timestamp.fromDate(now),
      'selectedPlan': _plan,
      'status': 'draft',
      'visibility': false, // Only the server publishes, after payment
      'paymentStatus': 'pending',
      ...await listingFields(),
    };
  }

  /// The map pin. A pin that came from a suggestion is dropped once the text
  /// names a different place.
  LatLng? get pin {
    final lat = answers.decimal('lat');
    final lng = answers.decimal('lng');
    if (lat == null || lng == null) return null;
    final suggestion = answers.string('pinFor');
    if (suggestion != null &&
        !text('location').text.contains(suggestion.split(',').first.trim())) {
      return null;
    }
    return LatLng(lat, lng);
  }

  /// Contact number to publish, or empty for chat only.
  String get phone => showPhone ? text('phone').text.trim() : '';

  bool _checkEverything() {
    for (var i = 0; i < steps.length; i++) {
      final found = steps[i].validate();
      if (found.isEmpty) continue;
      setState(() {
        _index = i;
        errors = found;
      });
      _say(found.values.first);
      return false;
    }
    if (phone.isNotEmpty && phone.length != 10) {
      setState(() => errors = {'phone': 'Enter 10 digits, or leave it empty'});
      return false;
    }
    if (photos.uploading) {
      _say('Photos are still uploading. Try again in a moment.');
      return false;
    }
    return true;
  }

  Future<void> _preview() async {
    if (!_checkEverything()) return;
    final data = await _document('preview');
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => preview({...data, 'id': 'preview'})),
    );
  }

  Future<void> _postFree() async {
    if (!_checkEverything()) return;
    if (_free.needsPhone) {
      if (!await showPhoneCodeSheet(context)) return;
      await _loadFreeOffer();
      if (!mounted) return;
      if (!_free.available) {
        _say('This phone number has already had its free listing.');
        return;
      }
    }
    await _post(free: true);
  }

  Future<void> _post({bool free = false}) async {
    if (!_checkEverything()) return;
    if (!free && (_plans[_plan]?.payable ?? 0) <= 0) {
      _say('This plan is not available. Pick another.');
      return;
    }
    try {
      final listings = FirebaseFirestore.instance.collection('listings');
      // A retry reuses the listing made by the first attempt
      var listingId = answers.string('listingId');
      if (listingId != null) {
        try {
          final existing = await listings.doc(listingId).get();
          if (existing.data()?['visibility'] == true) {
            return _succeeded(); // An earlier payment has gone through
          }
          if (answers.flag('paymentUnclear') && !await _confirmPayAgain()) {
            return;
          }
        } on FirebaseException catch (e) {
          if (e.code != 'permission-denied') rethrow;
          listingId = null; // The hidden listing was deleted
        }
      }
      if (listingId == null) {
        if (!await _withinDailyLimit()) return;
        listingId = listings.doc().id;
      }
      await listings
          .doc(listingId)
          .set(await _document(listingId))
          .timeout(const Duration(seconds: 30));
      answers['listingId'] = listingId;
      await _saveDraft();
      _rememberPhone();
      if (!mounted) return;
      if (free) {
        await FreeListingService.claim(listingId);
        return _succeeded();
      }
      await PaymentService().initiatePayment(
        context: context,
        planId: _plan,
        listingId: listingId,
        type: type,
        onSuccess: (_) => _succeeded(),
        onFailure: _failed,
      );
    } on FirebaseFunctionsException catch (e) {
      debugPrint('Could not post listing: ${e.code}');
      _say(e.code == 'internal' || e.message == null
          ? 'Could not post. Try again.'
          : e.message!);
      _loadFreeOffer();
    } catch (e) {
      debugPrint('Could not post listing: $e');
      _say('Could not post. Check your connection and try again.');
    }
  }

  Future<bool> _confirmPayAgain() async =>
      mounted &&
      await showDialog<bool>(
            context: context,
            builder:
                (context) => AlertDialog(
                  title: const Text('Pay again?'),
                  content: const Text(
                    'Your last payment may still be processing. Only continue if no money left your account.',
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: const Text('Wait'),
                    ),
                    TextButton(
                      onPressed: () => Navigator.pop(context, true),
                      child: const Text('Pay again'),
                    ),
                  ],
                ),
          ) ==
          true;

  Future<bool> _withinDailyLimit() async {
    try {
      final result = await RateLimitService().checkRateLimit('listings');
      if (result.allowed) return true;
      _say('You can post ${result.limit} listings a day. Try again tomorrow.');
      return false;
    } catch (e) {
      debugPrint('Rate limit check failed: $e');
      return true;
    }
  }

  /// Saves the number to the profile the first time it is given.
  Future<void> _rememberPhone() async {
    if (phone.length != 10) return;
    try {
      final saved = await UserUtils.getCurrentUserPhone();
      if (saved != null && saved.isNotEmpty) return;
      await ContactService.save(phone: '+91$phone');
    } catch (e) {
      debugPrint('Could not save phone: $e');
    }
  }

  Future<void> _succeeded() async {
    await _clearDraft();
    HapticFeedback.mediumImpact();
    AnalyticsService.log('listing_posted', {'type': type});
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder:
            (context) => PaymentSuccessPage(
              title: 'You are live!',
              message: 'People can now find your listing.',
              onContinue:
                  () => Navigator.of(context).popUntil((r) => r.isFirst),
            ),
      ),
    );
  }

  Future<void> _failed(String error) async {
    if (!paymentMayHaveGoneThrough(error)) {
      _say('Payment not completed. Your details are saved.');
      return;
    }
    // Never invite a second payment here. Posting again checks whether the
    // listing is live and asks before charging.
    answers['paymentUnclear'] = true;
    await _saveDraft();
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Checking your payment'),
            content: Text(
              '$error\n\nPlease do not pay again. Look in My Listings in a few minutes.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('OK'),
              ),
            ],
          ),
    );
    if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
  }

  // ---- building blocks for subclasses ----

  static const gap = SizedBox(height: LivoraTokens.space24);

  Widget heading(String label) => Padding(
    padding: const EdgeInsets.only(bottom: LivoraTokens.space8),
    child: Text(label, style: context.tokens.heading),
  );

  Widget errorLine(String key) =>
      errors[key] == null
          ? const SizedBox.shrink()
          : Text(
            errors[key]!,
            style: context.tokens.label.copyWith(color: context.tokens.danger),
          );

  Widget choice(String key, String label, Map<String, String> options) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          heading(label),
          LvChipGroup<String>(
            options: options,
            selected: answers.string(key),
            onChanged: (value) => edit(() => answers[key] = value),
          ),
          errorLine(key),
        ],
      );

  Widget multiChoice(String key, String label, Map<String, String> options) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          heading(label),
          LvMultiChipGroup<String>(
            options: options,
            selected: answers.list(key).toSet(),
            onChanged: (value) => edit(() => answers[key] = value.toList()),
          ),
          errorLine(key),
        ],
      );

  Widget money(String key, String label) => LvMoneyField(
    controller: text(key),
    label: label,
    errorText: errors[key],
    onChanged: (_) => _clearError(key),
  );

  Widget input(
    String key,
    String label, {
    String? helper,
    int maxLines = 1,
    int? maxLength,
    bool digits = false,
  }) => TextField(
    controller: text(key),
    maxLines: maxLines,
    maxLength: maxLength,
    keyboardType: digits ? TextInputType.number : null,
    inputFormatters: [if (digits) FilteringTextInputFormatter.digitsOnly],
    textCapitalization: TextCapitalization.sentences,
    onChanged: (_) => _clearError(key),
    decoration: InputDecoration(
      labelText: label,
      helperText: helper,
      errorText: errors[key],
    ),
  );

  void _clearError(String key) {
    if (errors.containsKey(key)) setState(() => errors.remove(key));
  }

  Widget dateField(String key, String label) {
    final date = answers.date(key);
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(label, style: context.tokens.heading),
      subtitle: Text(
        date == null
            ? 'Pick a date'
            : MaterialLocalizations.of(context).formatMediumDate(date),
        style: context.tokens.body,
      ),
      trailing: Icon(
        Icons.calendar_today_outlined,
        color: context.tokens.primaryText,
      ),
      onTap: () async {
        final today = DateUtils.dateOnly(DateTime.now());
        final picked = await showDatePicker(
          context: context,
          initialDate: date == null || date.isBefore(today) ? today : date,
          firstDate: today,
          lastDate: today.add(const Duration(days: 365)),
        );
        if (picked != null) {
          edit(() => answers[key] = picked.toIso8601String());
        }
      },
    );
  }

  Widget timeField(String key, String label) {
    final time = answers.time(key);
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(label, style: context.tokens.body),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(time?.format(context) ?? 'Not set', style: context.tokens.body),
          if (time != null)
            IconButton(
              tooltip: 'Clear $label',
              icon: const Icon(Icons.close),
              onPressed: () => edit(() => answers[key] = null),
            ),
        ],
      ),
      onTap: () async {
        final picked = await showTimePicker(
          context: context,
          initialTime: time ?? const TimeOfDay(hour: 9, minute: 0),
        );
        if (picked != null) {
          edit(() => answers[key] = '${picked.hour}:${picked.minute}');
        }
      },
    );
  }

  /// Address search, plus an exact pin when [withPin].
  Widget placeField(String label, {bool withPin = true}) {
    final t = context.tokens;
    final current = pin;
    final hasPin = current != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LocationAutocompleteField(
          controller: text('location'),
          label: label,
          hint: 'Start typing',
          icon: Icons.location_on_outlined,
          onLocationSelected:
              (result) => edit(() {
                answers['lat'] = result.latitude;
                answers['lng'] = result.longitude;
                answers['pinFor'] = text('location').text;
              }),
        ),
        errorLine('location'),
        if (withPin)
          TextButton.icon(
            icon: Icon(hasPin ? Icons.check_circle : Icons.map_outlined),
            label: Text(hasPin ? 'Pin set. Adjust it' : 'Set the pin on a map'),
            style: TextButton.styleFrom(
              foregroundColor: hasPin ? t.success : t.primaryText,
              minimumSize: const Size(48, LivoraTokens.minTouch),
            ),
            onPressed: () async {
              final picked = await Navigator.push<LatLng>(
                context,
                MaterialPageRoute(
                  builder:
                      (_) => MapLocationPicker(
                        initialLocation: current,
                      ),
                ),
              );
              if (picked != null) {
                edit(() {
                  answers['lat'] = picked.latitude;
                  answers['lng'] = picked.longitude;
                  answers['pinFor'] = null;
                });
              }
            },
          ),
        errorLine('pin'),
      ],
    );
  }

  Map<String, String> validatePlace({bool withPin = true}) => {
    if (text('location').text.trim().isEmpty) 'location': 'Add the location',
    if (withPin && pin == null)
      'pin': 'Set the pin so people can find it',
  };

  // ---- build ----

  @override
  Widget build(BuildContext context) {
    if (!_ready) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return PopScope(
      canPop: _index == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: KeyedSubtree(
        key: ValueKey(_index),
        child: _onPlanStep ? _planStep() : _formStep(steps[_index]),
      ),
    );
  }

  Widget _formStep(FormStep step) {
    final from = _index == 0 ? ListingPlans.lowest(_plans) : null;
    return LvStepScaffold(
      title: step.title,
      subtitle:
          from == null
              ? step.subtitle
              : 'Listing from ₹${formatIndian(from.round())}',
      progress: (_index + 1) / (steps.length + 1),
      onBack: _back,
      actions: [LvButton(label: 'Continue', onPressed: _next)],
      children: step.build(),
    );
  }

  Widget _planStep() {
    final price = _plans[_plan]?.payable;
    return LvStepScaffold(
      title: 'Review and post',
      progress: 1,
      onBack: _back,
      actions: [
        LvButton(
          label:
              price == null
                  ? 'Post'
                  : 'Pay ₹${formatIndian(price.round())} and post',
          onPressed: price == null ? null : () => _post(),
        ),
        if (_free.isShown)
          LvButton(
            label: 'Post free for ${_free.days} days',
            style: LvButtonStyle.secondary,
            onPressed: _postFree,
          ),
        LvButton(
          label: 'Preview',
          style: LvButtonStyle.text,
          onPressed: _preview,
        ),
      ],
      children: [
        if (showPhone) ...[
          TextField(
            controller: text('phone'),
            keyboardType: TextInputType.phone,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(10),
            ],
            onChanged: (_) => _clearError('phone'),
            decoration: InputDecoration(
              labelText: 'Phone (optional)',
              prefixText: '+91 ',
              helperText: 'Shown on your listing. Leave empty for chat only.',
              errorText: errors['phone'],
            ),
          ),
          gap,
        ],
        if (_free.isShown) ...[
          Text(
            'Your first listing can be free for ${_free.days} days. '
            '${_free.needsPhone ? 'Verify your phone to use it. ' : ''}'
            'You get one per phone number.',
            style: context.tokens.body,
          ),
          gap,
        ],
        heading('How long should it stay up?'),
        if (_plansFailed)
          LvButton(
            label: 'Could not load prices. Retry',
            style: LvButtonStyle.secondary,
            onPressed: _loadPlans,
          )
        else if (_plans.isEmpty)
          const Center(child: CircularProgressIndicator())
        else
          for (final e in _plans.entries)
            Padding(
              padding: const EdgeInsets.only(bottom: LivoraTokens.space12),
              child: PlanSelectionCard(
                planName: e.key,
                actualPrice: e.value.actual,
                discountedPrice: e.value.discounted,
                isSelected: _plan == e.key,
                onSelect: () => edit(() => answers['plan'] = e.key),
              ),
            ),
        const PlanInfoCard(),
      ],
    );
  }
}
