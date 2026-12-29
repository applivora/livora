import 'dart:async';
import 'package:flutter/material.dart';
import 'package:buddy/widgets/common/blocking_progress.dart';
import 'package:buddy/config/theme.dart';
import 'package:firebase_auth/firebase_auth.dart'; // Add this import at the top
import 'package:cloud_firestore/cloud_firestore.dart';
import '../services/firebase_storage_service.dart';
import 'package:image_picker/image_picker.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geoflutterfire2/geoflutterfire2.dart';
import '../api/map_location_picker.dart';
import 'location_autocomplete_field.dart';
import 'validation_widgets.dart';
import '../utils/user_utils.dart';
import '../services/rate_limit_service.dart';

import 'package:buddy/screens/payment/payment_success_page.dart';
import 'package:buddy/screens/payment/payment_failed_page.dart';
import 'package:buddy/services/payment_service.dart';
import 'package:buddy/widgets/common/plan_selection_card.dart';
import 'package:buddy/widgets/common/form_step_header.dart';

class ListHostelForm extends StatefulWidget {
  const ListHostelForm({super.key});

  @override
  State<ListHostelForm> createState() => _ListHostelFormState();
}

class _ListHostelFormState extends State<ListHostelForm>
    with TickerProviderStateMixin {
  // Phone number toggle and controller
  bool _sharePhoneNumber = true;
  final TextEditingController _phoneController = TextEditingController();
  String? _phoneError;
  late AnimationController _progressAnimationController;
  late AnimationController _slideAnimationController;
  late AnimationController _fabAnimationController;
  late Animation<double> _progressAnimation;
  late Animation<Offset> _slideAnimation;
  late Animation<double> _fabAnimation;

  int _currentStep = 0;
  final int _totalSteps = 6;

  // Double submission protection
  bool _isSubmitting = false;

  // Form controllers and data
  final _formKey = GlobalKey<FormState>();

  // Payment Plan
  String _selectedPlan = '1Day';
  Map<String, Map<String, double>> _planPrices = {};
  bool _isPlanPricesLoading = true;
  String? _planPricesError;
  StreamSubscription? _planPriceSubscription;

  // Basic Information
  final _titleController = TextEditingController();
  final _addressController = TextEditingController();
  final _landmarkController = TextEditingController();
  String _hostelType = 'Hostel';
  String _hostelFor = 'Male';

  // Room Types
  final Map<String, bool> _roomTypes = {
    '1 Bed Room (Private)': false,
    '2 Bed Room': false,
    '3 Bed Room': false,
    '4+ Bed Room': false,
  };
  final _startingPriceController = TextEditingController();

  // Facilities
  final Map<String, bool> _facilities = {
    'WiFi': false,
    'Laundry': false,
    'Mess': false,
    'Study Table': false,
    'Cupboard': false,
    'Geyser': false,
    'AC': false,
    'CCTV': false,
    'Lift': false,
    'Parking': false,
    'Attached Washroom': false,
    'Housekeeping': false,
  };

  // Rules & Restrictions
  bool _hasEntryTimings = false;
  TimeOfDay? _entryTime;
  String _smokingPolicy = 'No';
  String _drinkingPolicy = 'No';
  String _guestsPolicy = 'No';
  final String _petsPolicy = 'No';
  String _foodType = 'Veg';

  // Availability & Booking
  DateTime? _availableFromDate;
  final String _minimumStay = '1 month';
  final String _bookingMode = 'Call';

  // Photos
  final Map<String, String> _uploadedPhotos = {};
  final Map<String, bool> _photoLoadingStates = {
    'Room': false,
    'Washroom': false,
    'Building Front': false,
    'Common Area': false,
  };
  final imagePicker = ImagePicker();
  final List<String> _requiredPhotoTypes = [
    'Room',
    'Washroom',
    'Building Front',
    'Common Area',
  ];

  // Additional Information
  final _descriptionController = TextEditingController();
  final _offersController = TextEditingController();
  final _specialFeaturesController = TextEditingController();

  // Add at the top of _ListHostelFormState
  late ThemeData theme;
  late Color scaffoldBg;
  late Color cardColor;
  late Color textPrimary;
  late Color textSecondary;

  LatLng? _pickedLocation;

  @override
  void initState() {
    super.initState();
    _listenToPlanPrices();

    _progressAnimationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );

    _slideAnimationController = AnimationController(
      duration: const Duration(milliseconds: 400),
      vsync: this,
    );

    _fabAnimationController = AnimationController(
      duration: const Duration(milliseconds: 400),
      vsync: this,
    );

    _progressAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _progressAnimationController,
        curve: Curves.easeInOut,
      ),
    );

    _slideAnimation = Tween<Offset>(
      begin: const Offset(1.0, 0.0),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _slideAnimationController,
        curve: Curves.easeOutCubic,
      ),
    );

    _fabAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _fabAnimationController,
        curve: Curves.elasticOut,
      ),
    );

    _progressAnimationController.forward();
    _slideAnimationController.forward();
    _fabAnimationController.forward();
  }

  @override
  void dispose() {
    _planPriceSubscription?.cancel();
    _progressAnimationController.dispose();
    _slideAnimationController.dispose();
    _fabAnimationController.dispose();
    _titleController.dispose();
    _addressController.dispose();
    _landmarkController.dispose();
    _descriptionController.dispose();
    _offersController.dispose();
    _specialFeaturesController.dispose();
    _startingPriceController.dispose();
    _phoneController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  void _listenToPlanPrices() {
    _planPriceSubscription = FirebaseFirestore.instance
        .collection('plan_prices')
        .doc('list_hostelpg')
        .collection('day_wise_prices')
        .snapshots()
        .listen(
          (snapshot) {
            Map<String, Map<String, double>> prices = {};
            for (var d in snapshot.docs) {
              final data = d.data();
              double? actual =
                  (data['actual_price'] is int)
                      ? (data['actual_price'] as int).toDouble()
                      : (data['actual_price'] as num?)?.toDouble();
              double? discounted =
                  (data['discounted_price'] is int)
                      ? (data['discounted_price'] as int).toDouble()
                      : (data['discounted_price'] as num?)?.toDouble();
              prices[d.id] = {
                'actual': actual ?? 0,
                'discounted': discounted ?? 0,
              };
            }
            if (prices.isEmpty) {
              prices = {
                '1 day': {'actual': 29.0, 'discounted': 0.0},
                '7 days': {'actual': 149.0, 'discounted': 0.0},
                '15 days': {'actual': 249.0, 'discounted': 0.0},
                '1 month': {'actual': 399.0, 'discounted': 0.0},
              };
            }
            Map<String, String> firestoreToPlanKey = {
              '1 day': '1Day',
              '7 days': '7Day',
              '15 days': '15Day',
              '1 month': '1Month',
            };
            Map<String, Map<String, double>> mappedPrices = {};
            firestoreToPlanKey.forEach((firestoreKey, planKey) {
              if (prices.containsKey(firestoreKey)) {
                mappedPrices[planKey] = prices[firestoreKey]!;
              }
            });
            setState(() {
              _planPrices = mappedPrices;
              _isPlanPricesLoading = false;
              if (_planPrices.isNotEmpty &&
                  !_planPrices.containsKey(_selectedPlan)) {
                _selectedPlan = _planPrices.keys.first;
              }
            });
          },
          onError: (e) {
            setState(() {
              _planPricesError = 'Failed to load plan prices';
              _isPlanPricesLoading = false;
            });
          },
        );
  }

  void _nextStep() {
    // Validate current step before proceeding
    bool isValid = true;

    switch (_currentStep) {
      case 0: // Basic Details Step
        if (_titleController.text.trim().isEmpty) {
          ValidationSnackBar.showError(context, 'Please enter a listing title');
          isValid = false;
        } else if (_addressController.text.trim().isEmpty) {
          ValidationSnackBar.showError(context, 'Please enter exact address');
          isValid = false;
        }
        if (_sharePhoneNumber) {
          final phone = _phoneController.text.trim();
          if (phone.length != 10 || !RegExp(r'^\d{10}').hasMatch(phone)) {
            ValidationSnackBar.showError(
              context,
              'Please enter a valid 10-digit phone number',
            );
            setState(() {
              _phoneError = 'Enter a valid 10-digit number';
            });
            isValid = false;
          } else {
            setState(() {
              _phoneError = null;
            });
          }
        }
        break;
      case 1: // Room Types Step
        if (_startingPriceController.text.trim().isEmpty) {
          ValidationSnackBar.showError(
            context,
            'Please enter room starting price',
          );
          isValid = false;
        }
        break;
      case 4: // Photos Step - At least one photo is required
        // Check if at least one photo is uploaded
        bool hasAnyPhoto = _uploadedPhotos.values.any((url) => url.isNotEmpty);
        if (!hasAnyPhoto) {
          ValidationSnackBar.showError(
            context,
            'Please upload at least one photo',
          );
          isValid = false;
        }
        break;
    }

    if (!isValid) return;

    if (_currentStep < _totalSteps - 1) {
      setState(() {
        _currentStep++;
      });
      _updateProgress();
      _triggerSlideAnimation();
    }
  }

  void _previousStep() {
    if (_currentStep > 0) {
      setState(() {
        _currentStep--;
      });
      _updateProgress();
      _triggerSlideAnimation();
    }
  }

  void _updateProgress() {
    _progressAnimationController.reset();
    _progressAnimationController.forward();
  }

  void _triggerSlideAnimation() {
    _slideAnimationController.reset();
    _slideAnimationController.forward();
  }

  // Update this function to handle image picking and uploading
  Future<void> _pickAndUploadPhoto(String photoType) async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
    );
    if (picked != null) {
      setState(() {
        _photoLoadingStates[photoType] = true;
      });
      try {
        final url = await FirebaseStorageService.uploadImage(picked.path);
        if (url.isNotEmpty) {
          setState(() {
            _uploadedPhotos[photoType] = url;
            _photoLoadingStates[photoType] = false;
          });
          ValidationSnackBar.showSuccess(
            context,
            'Image uploaded successfully!',
          );
        } else {
          setState(() {
            _photoLoadingStates[photoType] = false;
          });
          ValidationSnackBar.showError(context, 'Failed to upload image');
        }
      } catch (e) {
        setState(() {
          _photoLoadingStates[photoType] = false;
        });
        ValidationSnackBar.showError(context, 'Upload failed: $e');
      }
    }
  }

  // _fetchPlanPrices() removed, replaced by _listenToPlanPrices()

  /// Runs the submit steps and always re-enables the button afterwards,
  /// even when a step fails, times out or returns early.
  Future<void> _submitForm() async {
    if (_isSubmitting) {
      debugPrint('Submission already in progress, ignoring duplicate click');
      return;
    }
    try {
      await _submitFormSteps();
    } catch (e) {
      debugPrint('Submit failed: $e');
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      } else {
        _isSubmitting = false;
      }
    }
  }

  Future<void> _submitFormSteps() async {
    // Prevent double submission
    if (_isSubmitting) {
      debugPrint('Submission already in progress, ignoring duplicate click');
      return;
    }

    if (!_formKey.currentState!.validate()) {
      ValidationSnackBar.showError(context, 'Please fill all required fields');
      return;
    }

    // Set submitting flag
    setState(() {
      _isSubmitting = true;
    });

    // Show progress right away so the tap gives feedback, and keep it
    // on screen (not dismissible) until the flow closes it.
    showBlockingProgress(context, 'Processing payment...');

    // Check rate limit before proceeding
    debugPrint('Submit: checking rate limit');
    final rateLimitService = RateLimitService();
    try {
      final result = await rateLimitService.checkRateLimit('listings');

      if (!result.allowed) {
        if (mounted) Navigator.of(context).pop(); // Close loading dialog
        ValidationSnackBar.showError(
          context,
          'Daily listing limit reached. You can create ${result.limit} listings per day. Try again after ${result.resetAt != null ? result.resetAt!.toLocal().toString().substring(0, 16) : "reset time"}.',
        );
        return;
      }
    } catch (e) {
      debugPrint('Rate limit check error: $e');
      // Continue - fail open
    }

    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        Navigator.of(context).pop(); // Close loading dialog
        ValidationSnackBar.showError(context, 'User not authenticated');
        return;
      }

      final userId = user.uid;

      // Plan expiry logic
      final planDuration = getPlanDuration(_selectedPlan);
      final now = DateTime.now();
      final expiryDate = now.add(planDuration);

      // Get username automatically from user account
      final username = await UserUtils.getCurrentUsername();
      // Get phone number from field if toggle is on, else empty
      String? phoneNumber =
          _sharePhoneNumber ? _phoneController.text.trim() : '';

      final data = {
        'userId': userId,
        'uid': userId,
        'type': 'hostel', // Add type for map search filtering
        'title':
            _titleController.text.isNotEmpty
                ? _titleController.text
                : 'Hostel/PG Accommodation',
        'location':
            _addressController.text.isNotEmpty
                ? _addressController.text
                : 'Address Not Provided',
        'hostelType': _hostelType,
        'hostelFor': _hostelFor,
        'startingAt':
            _startingPriceController.text.isNotEmpty
                ? int.parse(_startingPriceController.text)
                : 0,
        'rent':
            _startingPriceController.text.isNotEmpty
                ? int.parse(_startingPriceController.text)
                : 0,
        'contactPerson': username, // Automatically use username from account
        'contact': phoneNumber,
        'address': _addressController.text,
        'roomTypes': _roomTypes,
        'facilities': _facilities,
        'hasEntryTimings': _hasEntryTimings,
        'entryTime': _entryTime?.format(context),
        'smokingPolicy': _smokingPolicy,
        'drinkingPolicy': _drinkingPolicy,
        'guestsPolicy': _guestsPolicy,
        'petsPolicy': _petsPolicy,
        'foodType': _foodType,
        'availableFromDate': _availableFromDate?.toIso8601String(),
        'minimumStay': _minimumStay,
        'bookingMode': _bookingMode,
        'uploadedPhotos': _uploadedPhotos,
        'description':
            _descriptionController.text.isNotEmpty
                ? _descriptionController.text
                : 'Hostel/PG description provided.',
        'offers': _offersController.text,
        'specialFeatures': _specialFeaturesController.text,
        'createdAt': FieldValue.serverTimestamp(),
        'selectedPlan': _selectedPlan,
        'expiryDate': Timestamp.fromDate(expiryDate),
        'visibility':
            false, // Set to false initially, will be true after payment
        'paymentStatus': 'pending',
        'latitude': _pickedLocation?.latitude,
        'longitude': _pickedLocation?.longitude,
      };

      // Generate ID for the new listing
      final newHostelDocId =
          FirebaseFirestore.instance.collection('listings').doc().id;

      // Attach the map position, if one was picked
      final geo = GeoFlutterFire();
      if (_pickedLocation != null) {
        final geoPoint = geo.point(
          latitude: _pickedLocation!.latitude,
          longitude: _pickedLocation!.longitude,
        );
        data['position'] = geoPoint.data;
      }

      // Save the listing (hidden, payment pending) before payment. The
      // payment function only marks this document active; it does not
      // create the listing content.
      await FirebaseFirestore.instance
          .collection('listings')
          .doc(newHostelDocId)
          .set(data)
          .timeout(const Duration(seconds: 30));

      debugPrint('Submit: starting payment');
      await PaymentService().initiatePayment(
        context: context,
        planId: _selectedPlan,
        listingId: newHostelDocId,
        type: 'hostel',
        onSuccess: (paymentId) {
          if (mounted) {
            Navigator.of(context).pushReplacement(
              MaterialPageRoute(
                builder:
                    (context) => PaymentSuccessPage(
                      title: 'Listing Created!',
                      message: 'Your hostel listing is now live.',
                      onContinue: () {
                        Navigator.of(
                          context,
                        ).popUntil((route) => route.isFirst);
                      },
                    ),
              ),
            );
          }
        },
        onFailure: (error) {
          if (mounted) {
            Navigator.of(context).pushReplacement(
              MaterialPageRoute(
                builder:
                    (context) => PaymentFailedPage(
                      onContinue: () {
                        Navigator.of(
                          context,
                        ).popUntil((route) => route.isFirst);
                      },
                    ),
              ),
            );
          }
        },
      );
    } catch (e) {
      // Close loading dialog if still open
      if (Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
      }
      ValidationSnackBar.showError(context, 'Failed to submit: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    theme = Theme.of(context);
    scaffoldBg = theme.scaffoldBackgroundColor;
    cardColor =
        theme.brightness == Brightness.dark
            ? const Color(0xFF23262F)
            : const Color.fromARGB(255, 226, 227, 231);
    textPrimary = theme.textTheme.bodyLarge?.color ?? Colors.black;
    textSecondary =
        theme.textTheme.bodyMedium?.color?.withOpacity(0.7) ?? Colors.black54;

    return Scaffold(
      resizeToAvoidBottomInset: true,
      backgroundColor: scaffoldBg,
      appBar: AppBar(
        title: const Text('List Your Hostel/PG'),
        backgroundColor: scaffoldBg,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: Form(
        key: _formKey,
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    _buildProgressIndicator(),
                    _buildCurrentStepContent(),
                  ],
                ),
              ),
            ),
            _buildNavigationButtons(),
          ],
        ),
      ),
    );
  }

  Widget _buildProgressIndicator() {
    return Container(
      padding: const EdgeInsets.all(BuddyTheme.spacingLg),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Step ${_currentStep + 1} of $_totalSteps',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: BuddyTheme.textSecondaryColor,
                ),
              ),
              AnimatedBuilder(
                animation: _progressAnimation,
                builder: (context, child) {
                  return Text(
                    '${((_currentStep + _progressAnimation.value) / _totalSteps * 100).round()}%',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: BuddyTheme.primaryColor,
                      fontWeight: FontWeight.bold,
                    ),
                  );
                },
              ),
            ],
          ),
          const SizedBox(height: BuddyTheme.spacingXs),
          AnimatedBuilder(
            animation: _progressAnimation,
            builder: (context, child) {
              return LinearProgressIndicator(
                value: (_currentStep + _progressAnimation.value) / _totalSteps,
                backgroundColor: BuddyTheme.dividerColor,
                valueColor: AlwaysStoppedAnimation<Color>(
                  BuddyTheme.primaryColor,
                ),
                minHeight: 6,
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildStepContainer({required Widget child}) {
    return SlideTransition(
      position: _slideAnimation,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: BuddyTheme.spacingLg),
        child: child,
      ),
    );
  }

  Widget _buildCurrentStepContent() {
    switch (_currentStep) {
      case 0:
        return _buildBasicDetailsStep();
      case 1:
        return _buildRoomTypesStep();
      case 2:
        return _buildFacilitiesStep();
      case 3:
        return _buildRulesStep();
      case 4:
        return _buildPhotosStep();
      case 5:
        return _buildPaymentPlanStep();
      default:
        return Container();
    }
  }

  Widget _buildBasicDetailsStep() {
    return _buildStepContainer(
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildStepHeader(
              'Basic Information',
              'Enter your hostel/PG details',
            ),
            const SizedBox(height: BuddyTheme.spacingXl),

            _buildAnimatedTextField(
              controller: _titleController,
              label: 'Listing Title',
              hint: 'e.g., Boys PG near MIT-WPU with Mess',
              icon: Icons.title,
            ),
            const SizedBox(height: BuddyTheme.spacingLg),

            _buildSelectionCard(
              'Property Type',
              _hostelType,
              ['Hostel', 'PG'],
              (value) => setState(() => _hostelType = value),
              Icons.home_work,
            ),
            const SizedBox(height: BuddyTheme.spacingLg),

            _buildSelectionCard(
              'For',
              _hostelFor,
              ['Male', 'Female', 'Any'],
              (value) => setState(() => _hostelFor = value),
              Icons.people,
            ),
            const SizedBox(height: BuddyTheme.spacingLg),

            LocationAutocompleteField(
              controller: _addressController,
              label: 'Exact Address',
              hint: 'Start typing to search for locations...',
              icon: Icons.location_on,
              maxLines: 3,
            ),
            const SizedBox(height: BuddyTheme.spacingLg),

            // Map Picker Button for Location
            Padding(
              padding: const EdgeInsets.symmetric(
                vertical: BuddyTheme.spacingMd,
              ),
              child: ElevatedButton.icon(
                icon: Icon(Icons.map),
                label: Text(
                  _pickedLocation == null
                      ? 'Pick Location on Map'
                      : 'Location Selected',
                ),
                onPressed: () async {
                  final LatLng? result = await Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder:
                          (context) => MapLocationPicker(
                            initialLocation: _pickedLocation,
                            showRadiusPicker: false,
                          ),
                    ),
                  );
                  if (result != null) {
                    setState(() {
                      _pickedLocation = result;
                    });
                  }
                },
              ),
            ),
            // --- Phone number toggle and field ---
            Row(
              children: [
                Switch(
                  value: _sharePhoneNumber,
                  onChanged: (val) {
                    setState(() {
                      _sharePhoneNumber = val;
                      if (!val) {
                        _phoneError = null;
                        _phoneController.clear();
                      }
                    });
                  },
                  activeColor: BuddyTheme.primaryColor,
                ),
                const SizedBox(width: 8),
                const Text('Phone number'),
              ],
            ),
            if (_sharePhoneNumber) ...[
              TextField(
                controller: _phoneController,
                keyboardType: TextInputType.number,
                maxLength: 10,
                decoration: InputDecoration(
                  labelText: 'Enter your 10-digit phone number',
                  errorText: _phoneError,
                  counterText: '',
                  border: const OutlineInputBorder(),
                ),
                onChanged: (val) {
                  setState(() {
                    if (val.length != 10 ||
                        !RegExp(r'^\d{10} ').hasMatch(val)) {
                      _phoneError = 'Enter a valid 10-digit number';
                    } else {
                      _phoneError = null;
                    }
                  });
                },
              ),
              const SizedBox(height: 4),
              const Text(
                'People can contact you with the number you will enter here.',
                style: TextStyle(fontSize: 12, color: Colors.grey),
              ),
            ],
            const SizedBox(height: BuddyTheme.spacingLg),
            // --- End phone number section ---
          ],
        ),
      ),
    );
  }

  Widget _buildRoomTypesStep() {
    return _buildStepContainer(
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildStepHeader(
              '🛏️ Room Types and Price',
              'Configure your room types and pricing',
            ),
            const SizedBox(height: BuddyTheme.spacingXl),

            Container(
              padding: const EdgeInsets.all(BuddyTheme.spacingMd),
              decoration: BoxDecoration(
                color: cardColor,
                borderRadius: BorderRadius.circular(BuddyTheme.borderRadiusMd),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.05),
                    blurRadius: 10,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Available Room Types',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      color: textPrimary,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: BuddyTheme.spacingMd),
                  ..._roomTypes.entries.map(
                    (entry) => CheckboxListTile(
                      title: Text(entry.key),
                      value: entry.value,
                      onChanged: (bool? value) {
                        setState(() {
                          _roomTypes[entry.key] = value ?? false;
                        });
                      },
                      activeColor: BuddyTheme.primaryColor,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: BuddyTheme.spacingLg),

            Container(
              padding: const EdgeInsets.all(BuddyTheme.spacingMd),
              decoration: BoxDecoration(
                color: cardColor,
                borderRadius: BorderRadius.circular(BuddyTheme.borderRadiusMd),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.05),
                    blurRadius: 10,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Rooms starting at',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      color: textPrimary,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: BuddyTheme.spacingMd),
                  TextFormField(
                    controller: _startingPriceController,
                    keyboardType: TextInputType.number,
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Please enter starting price';
                      }
                      return null;
                    },
                    decoration: InputDecoration(
                      hintText: 'Enter starting price',
                      prefixText: '₹ ',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(
                          BuddyTheme.borderRadiusSm,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: BuddyTheme.spacingLg),
          ],
        ),
      ),
    );
  }

  Widget _buildFacilitiesStep() {
    return _buildStepContainer(
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildStepHeader(
              '🏠 Facilities & Amenities',
              'What facilities are available?',
            ),
            const SizedBox(height: BuddyTheme.spacingXl),

            _buildFacilitiesGrid(),
          ],
        ),
      ),
    );
  }

  Widget _buildRulesStep() {
    return _buildStepContainer(
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildStepHeader(
              '📜 Rules & Restrictions',
              'Set your hostel rules and policies',
            ),
            const SizedBox(height: BuddyTheme.spacingXl),

            _buildSwitchCard(
              'Entry Timings',
              'Do you have specific entry timings limit?',
              _hasEntryTimings,
              (value) => setState(() => _hasEntryTimings = value),
              Icons.access_time,
            ),

            if (_hasEntryTimings) ...[
              const SizedBox(height: BuddyTheme.spacingMd),
              _buildTimePickerCard(),
            ],

            const SizedBox(height: BuddyTheme.spacingLg),

            _buildSelectionCard(
              'Smoking Allowed',
              _smokingPolicy,
              ['Yes', 'No'],
              (value) => setState(() => _smokingPolicy = value),
              Icons.smoke_free,
            ),

            const SizedBox(height: BuddyTheme.spacingLg),

            _buildSelectionCard(
              'Drinking Allowed',
              _drinkingPolicy,
              ['Yes', 'No'],
              (value) => setState(() => _drinkingPolicy = value),
              Icons.no_drinks,
            ),

            const SizedBox(height: BuddyTheme.spacingLg),

            _buildSelectionCard(
              'Guests Allowed',
              _guestsPolicy,
              ['Yes', 'No'],
              (value) => setState(() => _guestsPolicy = value),
              Icons.people_outline,
            ),

            const SizedBox(height: BuddyTheme.spacingLg),

            _buildSelectionCard(
              'Food Type Provided',
              _foodType,
              ['Veg', 'Non-Veg', 'Both', 'Not Provided'],
              (value) => setState(() => _foodType = value),
              Icons.restaurant,
            ),

            const SizedBox(height: BuddyTheme.spacingXl),
          ],
        ),
      ),
    );
  }

  Widget _buildPhotosStep() {
    return _buildStepContainer(
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildStepHeader(
              '📸 Photo Uploads',
              'Add photos of your hostel/PG',
            ),
            const SizedBox(height: BuddyTheme.spacingXl),

            _buildPhotoUploadSection(),
          ],
        ),
      ),
    );
  }

  Widget _buildPaymentPlanStep() {
    return _buildStepContainer(
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildStepHeader(
              '💰 Payment Plan',
              'Choose how long to keep your listing active',
            ),
            const SizedBox(height: BuddyTheme.spacingXl),
            if (_isPlanPricesLoading)
              const Center(child: CircularProgressIndicator())
            else if (_planPricesError != null)
              Center(
                child: Text(
                  _planPricesError!,
                  style: TextStyle(color: Colors.red),
                ),
              )
            else if (_planPrices.isEmpty)
              Center(
                child: Text(
                  'No plans available',
                  style: TextStyle(color: Colors.red),
                ),
              )
            else
              ..._planPrices.entries.map(
                (plan) => Padding(
                  padding: const EdgeInsets.only(bottom: BuddyTheme.spacingMd),
                  child: _buildPlanCard(
                    plan.key,
                    plan.value['actual'] ?? 0,
                    discountedPrice: plan.value['discounted'] ?? 0,
                    isSelected: _selectedPlan == plan.key,
                    onSelect: () => setState(() => _selectedPlan = plan.key),
                  ),
                ),
              ),
            const SizedBox(height: BuddyTheme.spacingXl),
            _buildPlanInfoCard(),

            const SizedBox(height: BuddyTheme.spacingXl),
          ],
        ),
      ),
    );
  }

  Widget _buildPlanCard(
    String planName,
    double actualPrice, {
    double discountedPrice = 0,
    required bool isSelected,
    required VoidCallback onSelect,
  }) {
    return PlanSelectionCard(
      planName: planName,
      actualPrice: actualPrice,
      discountedPrice: discountedPrice,
      isSelected: isSelected,
      onSelect: onSelect,
    );
  }

  Widget _buildPlanInfoCard() {
    return const PlanInfoCard();
  }

  Widget _buildStepHeader(String title, String subtitle) {
    return FormStepHeader(title: title, subtitle: subtitle);
  }

  Widget _buildAnimatedTextField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    TextInputType? keyboardType,
    int maxLines = 1,
    String? Function(String?)? validator,
  }) {
    return TweenAnimationBuilder<double>(
      duration: const Duration(milliseconds: 400),
      tween: Tween(begin: 0.0, end: 1.0),
      builder: (context, value, child) {
        return Transform.scale(
          scale: 0.8 + (0.2 * value),
          child: Opacity(
            opacity: value,
            child: Container(
              decoration: BoxDecoration(
                color: cardColor,
                borderRadius: BorderRadius.circular(BuddyTheme.borderRadiusMd),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.05),
                    blurRadius: 10,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: TextFormField(
                controller: controller,
                keyboardType: keyboardType,
                maxLines: maxLines,
                validator: validator,
                style: TextStyle(color: textPrimary),
                decoration: InputDecoration(
                  labelText: label,
                  hintText: hint,
                  prefixIcon: Icon(icon, color: BuddyTheme.primaryColor),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(
                      BuddyTheme.borderRadiusMd,
                    ),
                    borderSide: BorderSide.none,
                  ),
                  filled: true,
                  fillColor: cardColor,
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildSelectionCard(
    String title,
    String selectedValue,
    List<String> options,
    Function(String) onChanged,
    IconData icon,
  ) {
    return TweenAnimationBuilder<double>(
      duration: const Duration(milliseconds: 400),
      tween: Tween(begin: 0.0, end: 1.0),
      builder: (context, value, child) {
        return Transform.translate(
          offset: Offset(50 * (1 - value), 0),
          child: Opacity(
            opacity: value,
            child: Container(
              padding: const EdgeInsets.all(BuddyTheme.spacingMd),
              decoration: BoxDecoration(
                color: cardColor,
                borderRadius: BorderRadius.circular(BuddyTheme.borderRadiusMd),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.05),
                    blurRadius: 10,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(icon, color: BuddyTheme.primaryColor),
                      const SizedBox(width: BuddyTheme.spacingMd),
                      Text(
                        title,
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: textPrimary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: BuddyTheme.spacingMd),
                  Wrap(
                    spacing: BuddyTheme.spacingSm,
                    runSpacing: BuddyTheme.spacingSm,
                    children:
                        options.map((option) {
                          final isSelected = selectedValue == option;
                          return InkWell(
                            onTap: () => onChanged(option),
                            borderRadius: BorderRadius.circular(
                              BuddyTheme.borderRadiusSm,
                            ),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: BuddyTheme.spacingMd,
                                vertical: BuddyTheme.spacingSm,
                              ),
                              decoration: BoxDecoration(
                                color:
                                    isSelected
                                        ? BuddyTheme.primaryColor
                                        : Colors.transparent,
                                borderRadius: BorderRadius.circular(
                                  BuddyTheme.borderRadiusSm,
                                ),
                                border: Border.all(
                                  color:
                                      isSelected
                                          ? BuddyTheme.primaryColor
                                          : Colors.grey.withOpacity(0.3),
                                ),
                              ),
                              child: Text(
                                option,
                                style: TextStyle(
                                  color:
                                      isSelected ? Colors.white : textPrimary,
                                  fontWeight:
                                      isSelected
                                          ? FontWeight.bold
                                          : FontWeight.normal,
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildSwitchCard(
    String title,
    String subtitle,
    bool value,
    Function(bool) onChanged,
    IconData icon,
  ) {
    return TweenAnimationBuilder<double>(
      duration: const Duration(milliseconds: 400),
      tween: Tween(begin: 0.0, end: 1.0),
      builder: (context, animValue, child) {
        return Transform.scale(
          scale: 0.8 + (0.2 * animValue),
          child: Opacity(
            opacity: animValue,
            child: Container(
              padding: const EdgeInsets.all(BuddyTheme.spacingMd),
              decoration: BoxDecoration(
                color: cardColor,
                borderRadius: BorderRadius.circular(BuddyTheme.borderRadiusMd),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.05),
                    blurRadius: 10,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Icon(icon, color: BuddyTheme.primaryColor),
                  const SizedBox(width: BuddyTheme.spacingMd),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: textPrimary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          subtitle,
                          style: TextStyle(fontSize: 12, color: textSecondary),
                        ),
                      ],
                    ),
                  ),
                  Switch(
                    value: value,
                    onChanged: onChanged,
                    activeThumbColor: BuddyTheme.primaryColor,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildFacilitiesGrid() {
    List<Widget> rows = [];
    List<String> keys = _facilities.keys.toList();

    int i = 0;
    while (i < keys.length) {
      String facility = keys[i];
      bool isLongName = facility.length > 12;

      if (isLongName) {
        rows.add(
          Padding(
            padding: const EdgeInsets.only(bottom: BuddyTheme.spacingMd),
            child: _buildFacilityItem(
              facility,
              _facilities[facility]!,
              fullWidth: true,
            ),
          ),
        );
        i++;
      } else {
        final String facility1 = keys[i];
        final Widget firstItem = _buildFacilityItem(
          facility1,
          _facilities[facility1]!,
        );
        i++;
        if (i < keys.length) {
          final String facility2 = keys[i];
          final Widget secondItem = _buildFacilityItem(
            facility2,
            _facilities[facility2]!,
          );

          rows.add(
            Padding(
              padding: const EdgeInsets.only(bottom: BuddyTheme.spacingSm),
              child: Row(
                children: [
                  Expanded(child: firstItem),
                  SizedBox(width: BuddyTheme.spacingSm),
                  Expanded(child: secondItem),
                ],
              ),
            ),
          );
          i++;
        } else {
          rows.add(
            Padding(
              padding: const EdgeInsets.only(bottom: BuddyTheme.spacingSm),
              child: Row(children: [Expanded(child: firstItem)]),
            ),
          );
        }
      }
    }

    return Column(children: rows);
  }

  Widget _buildFacilityItem(
    String facility,
    bool isSelected, {
    bool fullWidth = false,
  }) {
    return TweenAnimationBuilder<double>(
      duration: const Duration(milliseconds: 400),
      tween: Tween(begin: 0.0, end: 1.0),
      builder: (context, value, child) {
        return Transform.scale(
          scale: 0.8 + (0.2 * value),
          child: InkWell(
            onTap: () {
              setState(() {
                _facilities[facility] = !isSelected;
              });
            },
            child: Container(
              width: fullWidth ? double.infinity : null,
              padding: EdgeInsets.symmetric(
                horizontal: BuddyTheme.spacingMd,
                vertical: BuddyTheme.spacingSm,
              ),
              decoration: BoxDecoration(
                color:
                    isSelected
                        ? BuddyTheme.primaryColor.withOpacity(0.1)
                        : cardColor,
                borderRadius: BorderRadius.circular(BuddyTheme.borderRadiusMd),
                border: Border.all(
                  color:
                      isSelected
                          ? BuddyTheme.primaryColor
                          : Colors.grey.withOpacity(0.3),
                ),
              ),
              child: Text(
                facility,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: isSelected ? BuddyTheme.primaryColor : textSecondary,
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildTimePickerCard() {
    return Container(
      padding: const EdgeInsets.all(BuddyTheme.spacingMd),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(BuddyTheme.borderRadiusMd),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          const Icon(Icons.schedule, color: BuddyTheme.primaryColor),
          const SizedBox(width: BuddyTheme.spacingMd),
          Expanded(
            child: Text(
              'Entry Time Limit',
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          GestureDetector(
            onTap: () async {
              final TimeOfDay? picked = await showTimePicker(
                context: context,
                initialTime: _entryTime ?? const TimeOfDay(hour: 22, minute: 0),
              );
              if (picked != null) {
                setState(() {
                  _entryTime = picked;
                });
              }
            },
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: BuddyTheme.spacingMd,
                vertical: BuddyTheme.spacingSm,
              ),
              decoration: BoxDecoration(
                color: BuddyTheme.primaryColor.withOpacity(0.1),
                borderRadius: BorderRadius.circular(BuddyTheme.borderRadiusSm),
              ),
              child: Text(
                _entryTime?.format(context) ?? 'Select Time',
                style: TextStyle(
                  color: BuddyTheme.primaryColor,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDatePickerCard() {
    return TweenAnimationBuilder<double>(
      duration: const Duration(milliseconds: 600),
      tween: Tween(begin: 0.0, end: 1.0),
      builder: (context, value, child) {
        return Transform.scale(
          scale: 0.8 + (0.2 * value),
          child: Opacity(
            opacity: value,
            child: Container(
              padding: const EdgeInsets.all(BuddyTheme.spacingMd),
              decoration: BoxDecoration(
                color: cardColor,
                borderRadius: BorderRadius.circular(BuddyTheme.borderRadiusMd),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.05),
                    blurRadius: 10,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.calendar_today,
                    color: BuddyTheme.primaryColor,
                  ),
                  const SizedBox(width: BuddyTheme.spacingMd),
                  Expanded(
                    child: Text(
                      'Available From Date',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  GestureDetector(
                    onTap: () async {
                      final DateTime? picked = await showDatePicker(
                        context: context,
                        initialDate: _availableFromDate ?? DateTime.now(),
                        firstDate: DateTime.now(),
                        lastDate: DateTime.now().add(const Duration(days: 365)),
                      );
                      if (picked != null) {
                        setState(() {
                          _availableFromDate = picked;
                        });
                      }
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: BuddyTheme.spacingMd,
                        vertical: BuddyTheme.spacingSm,
                      ),
                      decoration: BoxDecoration(
                        color: BuddyTheme.primaryColor.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(
                          BuddyTheme.borderRadiusSm,
                        ),
                      ),
                      child: Text(
                        _availableFromDate != null
                            ? '${_availableFromDate!.day}/${_availableFromDate!.month}/${_availableFromDate!.year}'
                            : 'Select Date',
                        style: TextStyle(
                          color: BuddyTheme.primaryColor,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildPhotoUploadSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Property Photos *',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.bold,
            color: textPrimary,
          ),
        ),
        const SizedBox(height: BuddyTheme.spacingSm),
        Text(
          'Please upload at least one photo to proceed',
          style: theme.textTheme.bodySmall?.copyWith(color: textSecondary),
        ),
        const SizedBox(height: BuddyTheme.spacingMd),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            childAspectRatio: 1.2,
            crossAxisSpacing: BuddyTheme.spacingSm,
            mainAxisSpacing: BuddyTheme.spacingSm,
          ),
          itemCount: _requiredPhotoTypes.length,
          itemBuilder: (context, index) {
            String photoType = _requiredPhotoTypes[index];
            String? photoUrl = _uploadedPhotos[photoType];
            final isLoading = _photoLoadingStates[photoType] ?? false;

            return TweenAnimationBuilder<double>(
              duration: Duration(milliseconds: 300 + (index * 100)),
              tween: Tween(begin: 0.0, end: 1.0),
              builder: (context, value, child) {
                return Transform.scale(
                  scale: 0.8 + (0.2 * value),
                  child: Opacity(
                    opacity: value,
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap:
                            isLoading
                                ? null
                                : () => _pickAndUploadPhoto(photoType),
                        borderRadius: BorderRadius.circular(
                          BuddyTheme.borderRadiusMd,
                        ),
                        child: Container(
                          decoration: BoxDecoration(
                            color:
                                photoUrl != null
                                    ? BuddyTheme.primaryColor.withOpacity(0.1)
                                    : cardColor,
                            borderRadius: BorderRadius.circular(
                              BuddyTheme.borderRadiusMd,
                            ),
                            border: Border.all(
                              color:
                                  photoUrl != null
                                      ? BuddyTheme.primaryColor
                                      : BuddyTheme.borderColor,
                              style:
                                  photoUrl != null
                                      ? BorderStyle.solid
                                      : BorderStyle.none,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.05),
                                blurRadius: 8,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              if (isLoading) ...[
                                SizedBox(
                                  height: 40,
                                  width: 40,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 3,
                                    valueColor: AlwaysStoppedAnimation<Color>(
                                      BuddyTheme.primaryColor,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: BuddyTheme.spacingMd),
                                Text(
                                  'Uploading...',
                                  style: TextStyle(
                                    color: BuddyTheme.primaryColor,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ] else if (photoUrl != null) ...[
                                Expanded(
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(
                                      BuddyTheme.borderRadiusSm,
                                    ),
                                    child: Image.network(
                                      photoUrl,
                                      fit: BoxFit.cover,
                                      width: double.infinity,
                                      errorBuilder:
                                          (context, error, stackTrace) =>
                                              const Icon(
                                                Icons.broken_image,
                                                size: 32,
                                              ),
                                    ),
                                  ),
                                ),
                              ] else
                                Icon(
                                  Icons.add_a_photo_outlined,
                                  size: 32,
                                  color: textSecondary,
                                ),
                              if (!isLoading && photoUrl == null)
                                const SizedBox(height: BuddyTheme.spacingSm),
                              if (!isLoading)
                                Text(
                                  photoType,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color:
                                        photoUrl != null
                                            ? BuddyTheme.primaryColor
                                            : textSecondary,
                                    fontWeight:
                                        photoUrl != null
                                            ? FontWeight.w600
                                            : FontWeight.normal,
                                  ),
                                ),
                              if (!isLoading && photoUrl != null) ...[
                                const SizedBox(height: BuddyTheme.spacingXs),
                                Text(
                                  'Tap to change',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: textSecondary,
                                    fontSize: 10,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            );
          },
        ),
      ],
    );
  }

  Widget _buildNavigationButtons() {
    return SafeArea(
      child: Container(
        padding: const EdgeInsets.all(BuddyTheme.spacingLg),
        decoration: BoxDecoration(
          color: cardColor,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.1),
              blurRadius: 10,
              offset: const Offset(0, -2),
            ),
          ],
        ),
        child: Row(
          children: [
            if (_currentStep > 0) ...[
              Expanded(
                child: OutlinedButton(
                  onPressed: _previousStep,
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      vertical: BuddyTheme.spacingMd,
                    ),
                    side: BorderSide(color: BuddyTheme.primaryColor),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(
                        BuddyTheme.borderRadiusMd,
                      ),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.arrow_back, color: BuddyTheme.primaryColor),
                      const SizedBox(width: BuddyTheme.spacingSm),
                      Text(
                        'Previous',
                        style: TextStyle(color: BuddyTheme.primaryColor),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: BuddyTheme.spacingMd),
            ],
            Expanded(
              flex: _currentStep == 0 ? 1 : 1,
              child: ScaleTransition(
                scale: _fabAnimation,
                child: ElevatedButton(
                  onPressed:
                      _currentStep == _totalSteps - 1 ? _submitForm : _nextStep,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: BuddyTheme.primaryColor,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      vertical: BuddyTheme.spacingMd,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(
                        BuddyTheme.borderRadiusMd,
                      ),
                    ),
                    elevation: 2,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        _currentStep == _totalSteps - 1
                            ? 'Submit Listing'
                            : 'Next',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(width: BuddyTheme.spacingXs),
                      Icon(
                        _currentStep == _totalSteps - 1
                            ? Icons.check
                            : Icons.arrow_forward,
                        color: cardColor,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
