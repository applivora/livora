import 'dart:async';
import 'package:flutter/material.dart';
import 'package:buddy/widgets/common/blocking_progress.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:io';
import 'package:buddy/config/theme.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../services/firebase_storage_service.dart';
import 'location_autocomplete_field.dart';
import 'validation_widgets.dart';
import '../utils/user_utils.dart';
import '../utils/validation_helper.dart';
import '../services/rate_limit_service.dart';

import 'package:buddy/screens/payment/payment_success_page.dart';
import 'package:buddy/screens/payment/payment_failed_page.dart';
import 'package:buddy/services/payment_service.dart';
import 'package:buddy/widgets/common/plan_selection_card.dart';
import 'package:buddy/widgets/common/form_step_header.dart';

class RoomRequestForm extends StatefulWidget {
  const RoomRequestForm({super.key});

  @override
  State<RoomRequestForm> createState() => _RoomRequestFormState();
}

class _RoomRequestFormState extends State<RoomRequestForm>
    with TickerProviderStateMixin {
  bool _showPhoneNumber = true; // Toggle for phone number field
  // Phone number
  final TextEditingController _phoneController = TextEditingController();
  String? _phoneError;
  late AnimationController _progressAnimationController;
  late AnimationController _slideAnimationController;
  late AnimationController _fabAnimationController;
  late Animation<double> _progressAnimation;
  late Animation<Offset> _slideAnimation;
  late Animation<double> _fabAnimation;

  bool _isUploading = false;
  bool _isNavigating = false; // Add this flag to prevent rapid navigation
  DateTime _lastNavigationTime = DateTime.now();
  dynamic
  _profileImage; // Changed from File? to dynamic to support both File and XFile

  int _currentStep = 0;
  final int _totalSteps =
      5; // Updated total steps to remove contact details step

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

  // Basic Info
  final _ageController = TextEditingController();
  String _gender = 'Male';
  String _occupation = 'Student';
  final String _imageUrl = 'https://randomuser.me/api/portraits';

  // Room Requirements
  final _locationController = TextEditingController();
  DateTime? _moveInDate;
  String _preferredRoomType = 'Private';
  int _preferredFlatmates = 1;
  String _preferredFlatmateGender = 'Male Only';
  String _preferredRoomSize = '1RK';

  // Additional Preferences
  String _foodPreference = 'Veg';
  String _smokingPreference = 'No';
  String _drinkingPreference = 'No';
  String _furnishingPreference = 'Furnished';

  // Budget
  final _minBudgetController = TextEditingController();
  final _maxBudgetController = TextEditingController();

  late ThemeData theme;
  late Color scaffoldBg;
  late Color cardColor;
  late Color textPrimary;
  late Color textSecondary;

  @override
  void initState() {
    super.initState();
    _listenToPlanPrices();

    _progressAnimationController = AnimationController(
      duration: const Duration(milliseconds: 500),
      vsync: this,
    );

    _slideAnimationController = AnimationController(
      duration: const Duration(milliseconds: 300),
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
    _phoneController.dispose();
    _progressAnimationController.dispose();
    _slideAnimationController.dispose();
    _fabAnimationController.dispose();
    _ageController.dispose();
    _locationController.dispose();
    _minBudgetController.dispose();
    _maxBudgetController.dispose();
    super.dispose();
  }

  void _listenToPlanPrices() {
    _planPriceSubscription = FirebaseFirestore.instance
        .collection('plan_prices')
        .doc('room_request')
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

  void _showValidationError(String message) {
    ValidationSnackBar.showError(context, message);
  }

  void _showValidationSuccess(String message) {
    ValidationSnackBar.showSuccess(context, message);
  }

  void _nextStep() {
    if (_isNavigating || _currentStep >= _totalSteps - 1) return;

    final now = DateTime.now();
    if (now.difference(_lastNavigationTime).inMilliseconds < 300) {
      return; // Debounce check
    }

    // Validate required fields based on current step
    if (!_validateCurrentStep()) return;

    _isNavigating = true;
    _lastNavigationTime = now;

    setState(() {
      _currentStep++;
    });

    _isNavigating = false;
    _updateProgress();
    _triggerSlideAnimation();
  }

  bool _validateCurrentStep() {
    switch (_currentStep) {
      case 0: // Basic Info
        if (_ageController.text.trim().isEmpty) {
          _showValidationError('Please enter your age');
          return false;
        }
        final age = int.tryParse(_ageController.text.trim());
        if (age == null || age < 16 || age > 100) {
          _showValidationError('Please enter a valid age between 16 and 100');
          return false;
        }
        // Phone validation (optional if toggle is off)
        if (_showPhoneNumber) {
          if (_phoneController.text.trim().isEmpty) {
            _showValidationError('Please enter your phone number');
            _phoneError = 'Enter a valid 10-digit number';
            return false;
          }
          final phone = _phoneController.text.trim();
          if (phone.length != 10 || !RegExp(r'^\d{10}$').hasMatch(phone)) {
            _showValidationError('Please enter a valid 10-digit phone number');
            _phoneError = 'Enter a valid 10-digit number';
            return false;
          } else {
            _phoneError = null;
          }
        }
        break;
      case 1: // Room Requirements
        if (_locationController.text.trim().isEmpty) {
          _showValidationError('Please enter your preferred location');
          return false;
        }
        if (_minBudgetController.text.trim().isEmpty) {
          _showValidationError('Please enter your minimum budget');
          return false;
        }
        final minBudget = int.tryParse(_minBudgetController.text.trim());
        if (minBudget == null || minBudget <= 0) {
          _showValidationError('Please enter a valid minimum budget');
          return false;
        }
        if (_maxBudgetController.text.trim().isEmpty) {
          _showValidationError('Please enter your maximum budget');
          return false;
        }
        final maxBudget = int.tryParse(_maxBudgetController.text.trim());
        if (maxBudget == null || maxBudget <= 0) {
          _showValidationError('Please enter a valid maximum budget');
          return false;
        }
        if (maxBudget < minBudget) {
          _showValidationError(
            'Maximum budget cannot be less than minimum budget',
          );
          return false;
        }
        break;
      case 3: // Profile Photo
        if (_profileImage == null) {
          _showValidationError('Please upload a profile photo');
          return false;
        }
        break;
    }
    return true;
  }

  void _previousStep() {
    if (_isNavigating || _currentStep <= 0) return;

    final now = DateTime.now();
    if (now.difference(_lastNavigationTime).inMilliseconds < 300) {
      return; // Debounce check
    }

    _isNavigating = true;
    _lastNavigationTime = now;

    setState(() {
      _currentStep--;
    });

    _isNavigating = false;
    _updateProgress();
    _triggerSlideAnimation();
  }

  void _updateProgress() {
    _progressAnimationController.reset();
    _progressAnimationController.forward();
  }

  void _triggerSlideAnimation() {
    _slideAnimationController.reset();
    _slideAnimationController.forward();
  }

  Future<String?> _uploadProfileImageIfNeeded() async {
    if (_profileImage == null) {
      debugPrint('No profile image selected for upload');
      return null;
    }

    setState(() => _isUploading = true);
    try {
      debugPrint('Uploading profile image: ${_profileImage!.path}');
      final url = await FirebaseStorageService.uploadImage(
        kIsWeb ? _profileImage : _profileImage!.path,
      );
      debugPrint('Profile image uploaded successfully: $url');
      return url;
    } catch (e) {
      debugPrint('Error uploading profile image: $e');
      ValidationSnackBar.showError(context, 'Error uploading image: $e');
      return null;
    } finally {
      setState(() => _isUploading = false);
    }
  }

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
    showBlockingProgress(context, 'Creating request and processing payment...');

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

      // Get the plan price
      final planPrice = _planPrices[_selectedPlan]?['actual'] ?? 0.0;
      if (planPrice <= 0) {
        Navigator.of(context).pop(); // Close loading dialog
        ValidationSnackBar.showError(context, 'Invalid plan price');
        return;
      }

      // Plan expiry logic
      final planDuration = getPlanDuration(_selectedPlan);
      final now = DateTime.now();
      final expiryDate = now.add(planDuration);

      // Get username automatically from user account
      final username = await UserUtils.getCurrentUsername();
      // Use phone from field if enabled, else empty string
      final phone = _showPhoneNumber ? _phoneController.text.trim() : '';

      final requestData = {
        'userId': userId,
        'uid': userId,
        'type': 'flatmate',
        'title':
            'Room/Flatmate Request in ${_locationController.text.isNotEmpty ? _locationController.text : "City"}',
        'description':
            'Looking for room/flatmate accommodation. Budget: ${_minBudgetController.text.isNotEmpty ? _minBudgetController.text : "As specified"}. Preference: $_preferredRoomType.',
        'name': username, // Automatically use username from account
        'phone': phone,
        'email': user.email ?? '',
        'age': _ageController.text,
        'gender': _gender,
        'occupation': _occupation,
        'budget': _minBudgetController.text,
        'rent':
            _minBudgetController.text.isNotEmpty
                ? (int.tryParse(_minBudgetController.text) ?? 100)
                : 100,
        'price':
            _minBudgetController.text.isNotEmpty
                ? (int.tryParse(_minBudgetController.text) ?? 100)
                : 100,
        'location':
            _locationController.text.isNotEmpty
                ? _locationController.text
                : 'Location Specified',
        'roomType': _preferredRoomType,
        'preferredRoomSize': _preferredRoomSize,
        'preferredFlatmates': _preferredFlatmates,
        'preferredFlatmateGender': _preferredFlatmateGender,
        'furnishing': _furnishingPreference,
        'foodPreference': _foodPreference,
        'smokingPolicy': _smokingPreference, // Fixed key
        'drinkingPolicy': _drinkingPreference, // Fixed key
        'moveInDate': _moveInDate?.toIso8601String(),
        'profilePhoto':
            _profileImage != null
                ? await FirebaseStorageService.uploadImage(
                  kIsWeb ? _profileImage : _profileImage!.path,
                )
                : null,
        'createdAt': Timestamp.now(),
        'selectedPlan': _selectedPlan,
        'expiryDate': Timestamp.fromDate(expiryDate),
        'visibility':
            false, // Set to false initially, will be true after payment
        'paymentStatus': 'pending',
        'latitude': null,
        'longitude': null,
      };

      debugPrint(
        'Submitting flatmate request with data: ${requestData.toString()}',
      );

      // First, create the request with pending payment status
      final docRef = await FirebaseFirestore.instance
          .collection('listings')
          .add(requestData)
          .timeout(const Duration(seconds: 30));

      debugPrint(
        'Flatmate request submitted successfully with ID: ${docRef.id}',
      );

      // Initiate Payment Flow
      debugPrint('Submit: starting payment');
      await PaymentService().initiatePayment(
        context: context,
        planId: _selectedPlan,
        listingId: docRef.id,
        type: 'flatmate',
        onSuccess: (paymentId) {
          if (mounted) {
            Navigator.of(context).pushReplacement(
              MaterialPageRoute(
                builder:
                    (context) => PaymentSuccessPage(
                      title: 'Request Posted!',
                      message: 'Your room request is now live.',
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

      // Cache invalidation handled by OptimizedDataService
      debugPrint('Flatmate cache invalidated');
    } catch (e) {
      // Close loading dialog if still open
      if (Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
      }
      debugPrint('Error submitting flatmate request: $e');
      if (mounted) {
        ValidationSnackBar.showError(context, 'Error submitting request: $e');
      }
    } finally {
      if (mounted) setState(() => _isUploading = false);
    }
  }

  // _fetchPlanPrices() removed, replaced by _listenToPlanPrices()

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
        title: const Text('Room Request'),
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

  Widget _buildCurrentStepContent() {
    switch (_currentStep) {
      case 0:
        return _buildBasicInfoStep();
      case 1:
        return _buildRoomRequirementsStep();
      case 2:
        return _buildAdditionalPreferencesStep();
      case 3:
        return _buildProfilePhotoStep();
      case 4:
        return _buildPaymentPlanStep();
      default:
        return Container();
    }
  }

  Widget _buildBasicInfoStep() {
    return _buildStepContainer(
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildStepHeader('👤 Basic Information', 'Tell us about yourself'),
            const SizedBox(height: BuddyTheme.spacingXl),

            _buildAnimatedTextField(
              controller: _ageController,
              label: 'Age *',
              hint: 'Enter your age',
              icon: Icons.calendar_today_outlined,
              keyboardType: TextInputType.number,
            ),

            const SizedBox(height: BuddyTheme.spacingLg),

            _buildSelectionCard(
              'Gender',
              _gender,
              ['Male', 'Female', 'Other'],
              (value) => setState(() => _gender = value),
              Icons.people_outline,
            ),

            const SizedBox(height: BuddyTheme.spacingLg),

            _buildSelectionCard(
              'Occupation',
              _occupation,
              ['Student', 'Working Professional', 'Other'],
              (value) => setState(() => _occupation = value),
              Icons.work_outline,
            ),

            const SizedBox(height: BuddyTheme.spacingLg),

            // Toggle for phone number
            Row(
              children: [
                Switch(
                  value: _showPhoneNumber,
                  onChanged: (val) {
                    setState(() {
                      _showPhoneNumber = val;
                      if (!val) {
                        _phoneController.clear();
                        _phoneError = null;
                      }
                    });
                  },
                  activeColor: BuddyTheme.primaryColor,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _showPhoneNumber ? 'Phone number' : 'Skip phone number',
                    style: TextStyle(
                      color: _showPhoneNumber ? Colors.white : Colors.grey,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),

            if (_showPhoneNumber) ...[
              TextField(
                controller: _phoneController,
                keyboardType: TextInputType.number,
                maxLength: 10,
                decoration: InputDecoration(
                  labelText: 'Phone Number (10 digits)',
                  errorText: _phoneError,
                  counterText: '',
                  border: const OutlineInputBorder(),
                ),
                onChanged: (val) {
                  setState(() {
                    if (val.length != 10 ||
                        !RegExp(r'^\d{10}$').hasMatch(val)) {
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

            const SizedBox(height: BuddyTheme.spacingXl),
          ],
        ),
      ),
    );
  }

  Widget _buildRoomRequirementsStep() {
    return _buildStepContainer(
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildStepHeader(
              '🏠 Room Requirements',
              'What are you looking for?',
            ),
            const SizedBox(height: BuddyTheme.spacingXl),

            LocationAutocompleteField(
              controller: _locationController,
              label: 'Preferred Location *',
              hint: 'Start typing to search for locations...',
              icon: Icons.location_on_outlined,
              maxLines: 2,
            ),

            const SizedBox(height: BuddyTheme.spacingLg),

            _buildAnimatedTextField(
              controller: _minBudgetController,
              label: 'Min Budget (₹) *',
              hint: 'Minimum',
              icon: Icons.currency_rupee,
              keyboardType: TextInputType.number,
            ),

            const SizedBox(height: BuddyTheme.spacingLg),

            _buildAnimatedTextField(
              controller: _maxBudgetController,
              label: 'Max Budget (₹) *',
              hint: 'Maximum',
              icon: Icons.currency_rupee,
              keyboardType: TextInputType.number,
            ),

            const SizedBox(height: BuddyTheme.spacingLg),

            _buildDateSelector(),

            const SizedBox(height: BuddyTheme.spacingLg),

            _buildSelectionCard(
              'Preferred Room Type',
              _preferredRoomType,
              ['Shared', 'Private'],
              (value) => setState(() => _preferredRoomType = value),
              Icons.bed_outlined,
            ),

            const SizedBox(height: BuddyTheme.spacingLg),

            _buildSelectionCard(
              'Preferred Room Size',
              _preferredRoomSize,
              ['1RK', '1BHK', '2+ BHK'],
              (value) => setState(() => _preferredRoomSize = value),
              Icons.bed_outlined,
            ),

            const SizedBox(height: BuddyTheme.spacingLg),

            _buildCounterCard(
              'Preferred Number of Flatmates',
              _preferredFlatmates,
              (value) => setState(() => _preferredFlatmates = value),
              Icons.people_outline,
            ),

            const SizedBox(height: BuddyTheme.spacingLg),

            _buildSelectionCard(
              'Preferred Flatmate Gender',
              _preferredFlatmateGender,
              ['Male Only', 'Female Only', 'Mixed'],
              (value) => setState(() => _preferredFlatmateGender = value),
              Icons.people,
            ),

            const SizedBox(height: BuddyTheme.spacingXl),
          ],
        ),
      ),
    );
  }

  Widget _buildAdditionalPreferencesStep() {
    return _buildStepContainer(
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildStepHeader(
              '⚙ Additional Preferences',
              'Set your preferences',
            ),
            const SizedBox(height: BuddyTheme.spacingXl),

            _buildSelectionCard(
              'Food Preference',
              _foodPreference,
              ['Veg', 'Non-Veg', 'Eggetarian', "Doesn't Matter"],
              (value) => setState(() => _foodPreference = value),
              Icons.restaurant_outlined,
            ),

            const SizedBox(height: BuddyTheme.spacingLg),

            _buildSelectionCard(
              'Smoking',
              _smokingPreference,
              ['No', 'Yes', "Don't Mind"],
              (value) => setState(() => _smokingPreference = value),
              Icons.smoke_free,
            ),

            const SizedBox(height: BuddyTheme.spacingLg),

            _buildSelectionCard(
              'Drinking',
              _drinkingPreference,
              ['No', 'Yes', "Don't Mind"],
              (value) => setState(() => _drinkingPreference = value),
              Icons.local_bar_outlined,
            ),

            const SizedBox(height: BuddyTheme.spacingLg),

            _buildSelectionCard(
              'Furnishing Preference',
              _furnishingPreference,
              ['Furnished', 'Semi-furnished', 'Unfurnished'],
              (value) => setState(() => _furnishingPreference = value),
              Icons.chair_outlined,
            ),

            const SizedBox(height: BuddyTheme.spacingXl),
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
  }) {
    return Container(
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
        style: TextStyle(color: textPrimary),
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          prefixIcon: Icon(icon, color: BuddyTheme.primaryColor),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(BuddyTheme.borderRadiusMd),
            borderSide: BorderSide.none,
          ),
          filled: true,
          fillColor: cardColor,
        ),
      ),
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
      duration: const Duration(milliseconds: 600),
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
                      const SizedBox(width: BuddyTheme.spacingSm),
                      Text(
                        title,
                        style: theme.textTheme.titleMedium?.copyWith(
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
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: BuddyTheme.spacingMd,
                                vertical: BuddyTheme.spacingSm,
                              ),
                              decoration: BoxDecoration(
                                color:
                                    isSelected
                                        ? BuddyTheme.primaryColor
                                        : BuddyTheme.primaryColor.withOpacity(
                                          0.1,
                                        ),
                                borderRadius: BorderRadius.circular(
                                  BuddyTheme.borderRadiusSm,
                                ),
                              ),
                              child: Text(
                                option,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color:
                                      isSelected
                                          ? Colors.white
                                          : BuddyTheme.primaryColor,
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
    IconData icon, [
    ThemeData? theme,
    Color? cardColor,
    Color? textPrimary,
    Color? textSecondary,
  ]) {
    final t = theme ?? Theme.of(context);
    final c = cardColor ?? t.cardColor;
    final tp = textPrimary ?? t.textTheme.bodyLarge?.color ?? Colors.black;
    final ts =
        textSecondary ??
        t.textTheme.bodyMedium?.color?.withOpacity(0.7) ??
        Colors.black54;

    return Container(
      padding: const EdgeInsets.all(BuddyTheme.spacingMd),
      decoration: BoxDecoration(
        color: c,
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
                  style: t.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: tp,
                  ),
                ),
                Text(
                  subtitle,
                  style: t.textTheme.bodySmall?.copyWith(color: ts),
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
    );
  }

  Widget _buildCounterCard(
    String title,
    int value,
    Function(int) onChanged,
    IconData icon, [
    ThemeData? theme,
    Color? cardColor,
    Color? textPrimary,
  ]) {
    final t = theme ?? Theme.of(context);
    final c = cardColor ?? t.cardColor;
    final tp = textPrimary ?? t.textTheme.bodyLarge?.color ?? Colors.black;

    return Container(
      padding: const EdgeInsets.all(BuddyTheme.spacingMd),
      decoration: BoxDecoration(
        color: c,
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
            child: Text(
              title,
              style: t.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
                color: tp,
              ),
            ),
          ),
          Row(
            children: [
              IconButton(
                onPressed: value > 0 ? () => onChanged(value - 1) : null,
                icon: const Icon(Icons.remove_circle_outline),
                color: value > 0 ? BuddyTheme.primaryColor : t.disabledColor,
              ),
              Container(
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
                  value.toString(),
                  style: TextStyle(
                    color: BuddyTheme.primaryColor,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              IconButton(
                onPressed: () => onChanged(value + 1),
                icon: const Icon(Icons.add_circle_outline),
                color: BuddyTheme.primaryColor,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDateSelector([
    ThemeData? theme,
    Color? cardColor,
    Color? textPrimary,
  ]) {
    final t = theme ?? Theme.of(context);
    final c = cardColor ?? t.cardColor;
    final tp = textPrimary ?? t.textTheme.bodyLarge?.color ?? Colors.black;
    final scaffoldBg = t.scaffoldBackgroundColor;
    final textSecondary =
        t.textTheme.bodyMedium?.color?.withOpacity(0.7) ?? Colors.black54;

    return TweenAnimationBuilder<double>(
      duration: const Duration(milliseconds: 600),
      tween: Tween(begin: 0.0, end: 1.0),
      builder: (context, value, child) {
        return Transform.translate(
          offset: Offset(50 * (1 - value), 0),
          child: Opacity(
            opacity: value,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.calendar_today_outlined,
                      color: BuddyTheme.primaryColor,
                    ),
                    const SizedBox(width: BuddyTheme.spacingSm),
                    Text(
                      'Move-in Date',
                      style: t.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: tp,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: BuddyTheme.spacingMd),
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () async {
                      final DateTime? picked = await showDatePicker(
                        context: context,
                        initialDate: _moveInDate ?? DateTime.now(),
                        firstDate: DateTime.now(),
                        lastDate: DateTime.now().add(const Duration(days: 365)),
                        builder: (context, child) {
                          return Theme(
                            data: t.copyWith(
                              colorScheme: t.colorScheme.copyWith(
                                primary: BuddyTheme.primaryColor,
                              ),
                            ),
                            child: child!,
                          );
                        },
                      );
                      if (picked != null && picked != _moveInDate) {
                        setState(() {
                          _moveInDate = picked;
                        });
                      }
                    },
                    borderRadius: BorderRadius.circular(
                      BuddyTheme.borderRadiusMd,
                    ),
                    child: Container(
                      padding: const EdgeInsets.all(BuddyTheme.spacingMd),
                      decoration: BoxDecoration(
                        color: scaffoldBg,
                        borderRadius: BorderRadius.circular(
                          BuddyTheme.borderRadiusMd,
                        ),
                        border: Border.all(color: BuddyTheme.borderColor),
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
                          Icon(Icons.event, color: BuddyTheme.primaryColor),
                          const SizedBox(width: BuddyTheme.spacingSm),
                          Expanded(
                            child: Text(
                              _moveInDate != null
                                  ? '${_moveInDate!.day}/${_moveInDate!.month}/${_moveInDate!.year}'
                                  : 'Select Date',
                              style: t.textTheme.bodyMedium?.copyWith(
                                color: _moveInDate != null ? tp : textSecondary,
                              ),
                            ),
                          ),
                          Icon(Icons.arrow_drop_down, color: textSecondary),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildNavigationButtons() {
    return Container(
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
      child: SafeArea(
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
                          ? 'Submit Request'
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
          ],
        ),
      ),
    );
  }

  Future<void> _pickImage() async {
    try {
      final pickedFile = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
      );
      if (pickedFile != null) {
        setState(() {
          _profileImage = pickedFile;
        });
        debugPrint('Image picked: ${pickedFile.path}');
        debugPrint('Image name: ${pickedFile.name}');
        debugPrint('Image size: ${await pickedFile.length()} bytes');
      }
    } catch (e) {
      debugPrint('Error picking image: $e');
      ValidationSnackBar.showError(context, 'Error picking image: $e');
    }
  }

  Widget _buildProfilePhotoStep() {
    return _buildStepContainer(
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildStepHeader(
              '📸 Profile Photo *',
              'Add a profile photo to your request (Required)',
            ),
            const SizedBox(height: BuddyTheme.spacingXl),
            Center(
              child: GestureDetector(
                onTap: _pickImage,
                child: Container(
                  width: 200,
                  height: 200,
                  decoration: BoxDecoration(
                    color: cardColor,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: BuddyTheme.primaryColor.withOpacity(0.3),
                      width: 2,
                    ),
                  ),
                  child:
                      _profileImage != null
                          ? ClipOval(
                            child:
                                kIsWeb
                                    ? Image.network(
                                      _profileImage.path,
                                      width: 200,
                                      height: 200,
                                      fit: BoxFit.cover,
                                      errorBuilder: (
                                        context,
                                        error,
                                        stackTrace,
                                      ) {
                                        debugPrint(
                                          'Error loading web image: $error',
                                        );
                                        return Container(
                                          width: 200,
                                          height: 200,
                                          color: cardColor,
                                          child: Icon(
                                            Icons.person,
                                            size: 80,
                                            color: BuddyTheme.primaryColor,
                                          ),
                                        );
                                      },
                                    )
                                    : Image.file(
                                      File(_profileImage.path),
                                      width: 200,
                                      height: 200,
                                      fit: BoxFit.cover,
                                      errorBuilder: (
                                        context,
                                        error,
                                        stackTrace,
                                      ) {
                                        debugPrint(
                                          'Error loading mobile image: $error',
                                        );
                                        return Container(
                                          width: 200,
                                          height: 200,
                                          color: cardColor,
                                          child: Icon(
                                            Icons.person,
                                            size: 80,
                                            color: BuddyTheme.primaryColor,
                                          ),
                                        );
                                      },
                                    ),
                          )
                          : Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.add_a_photo_outlined,
                                color: BuddyTheme.primaryColor,
                                size: 40,
                              ),
                              const SizedBox(height: BuddyTheme.spacingSm),
                              Text(
                                'Tap to add photo *',
                                style: TextStyle(
                                  color: BuddyTheme.primaryColor,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                ),
              ),
            ),
            if (_isUploading)
              Padding(
                padding: const EdgeInsets.only(top: BuddyTheme.spacingLg),
                child: Center(
                  child: Column(
                    children: const [
                      CircularProgressIndicator(),
                      SizedBox(height: BuddyTheme.spacingSm),
                      Text('Uploading photo...'),
                    ],
                  ),
                ),
              ),
          ],
        ),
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
}
