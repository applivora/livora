import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:share_plus/share_plus.dart';
import 'package:buddy/config/theme.dart';
import 'package:buddy/screens/chat/chat_screen.dart';
import 'package:buddy/services/user_repository.dart';
import 'package:buddy/services/membership_service.dart';
import 'package:buddy/widgets/premium_plan_prompt_sheet.dart';
import 'package:buddy/widgets/report_dialog.dart';
import 'package:buddy/widgets/property_details_ad_card.dart';
import 'package:buddy/services/monetization_resolver.dart';
import 'package:buddy/widgets/common/listed_by_card.dart';
import 'package:buddy/widgets/common/listing_bottom_action_bar.dart';
import 'package:buddy/widgets/common/full_screen_image_gallery.dart';
import 'package:buddy/utils/date_helper.dart';

class PropertyData {
  final String title;
  final String location;
  final String availableFrom;
  final String roomType;
  final String flatSize;
  final String furnishing;
  final String bathroom;
  final double monthlyRent;
  final double securityDeposit;
  final double brokerage;
  final int currentFlatmates;
  final int maxFlatmates;
  final String gender;
  final String occupation;
  final Map<String, String> images;
  final List<String> amenities;
  final String description;
  final String ownerName;
  final Map<String, String> preferences;
  final String? phone;
  final String? uid;
  final bool sharePhoneNumber;
  final double? latitude;
  final double? longitude;

  PropertyData({
    required this.title,
    required this.location,
    required this.availableFrom,
    required this.roomType,
    required this.flatSize,
    required this.furnishing,
    required this.bathroom,
    required this.monthlyRent,
    required this.securityDeposit,
    required this.brokerage,
    required this.currentFlatmates,
    required this.maxFlatmates,
    required this.gender,
    required this.occupation,
    required this.images,
    required this.amenities,
    required this.description,
    required this.ownerName,
    required this.preferences,
    this.phone,
    this.uid,
    this.sharePhoneNumber = false,
    this.latitude,
    this.longitude,
  });

  factory PropertyData.fromJson(Map<String, dynamic> json) {
    double parseNumericValue(dynamic value) {
      if (value is num) return value.toDouble();
      if (value is String) return double.tryParse(value) ?? 0.0;
      return 0.0;
    }

    int parseIntValue(dynamic value) {
      if (value is num) return value.toInt();
      if (value is String) return int.tryParse(value) ?? 0;
      return 0;
    }

    return PropertyData(
      title: json['title'] ?? '',
      location: json['location'] ?? '',
      availableFrom: json['availableFromDate'] ?? '',
      roomType: json['roomType'] ?? '',
      flatSize: json['flatSize'] ?? '',
      furnishing: json['furnishing'] ?? '',
      bathroom: json['bathroom'] ?? '',
      monthlyRent: parseNumericValue(json['monthlyRent']),
      securityDeposit: parseNumericValue(json['securityDeposit']),
      brokerage: parseNumericValue(json['brokerage']),
      currentFlatmates: parseIntValue(json['currentFlatmates']),
      maxFlatmates: parseIntValue(json['maxFlatmates']),
      gender: json['gender'] ?? '',
      occupation: json['occupation'] ?? '',
      images:
          (json['images'] as Map<String, dynamic>?)?.map(
            (key, value) => MapEntry(key, value.toString()),
          ) ??
          {},
      amenities:
          (json['amenities'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          [],
      description: json['description'] ?? '',
      ownerName: json['ownerName'] ?? '',
      preferences:
          (json['preferences'] as Map<String, dynamic>?)?.map(
            (key, value) => MapEntry(key, value?.toString() ?? ''),
          ) ??
          {},
      phone: json['contact'] as String?,
      uid: json['uid'] as String?,
      sharePhoneNumber: json['sharePhoneNumber'] ?? false,
      latitude: json['latitude']?.toDouble(),
      longitude: json['longitude']?.toDouble(),
    );
  }
}

class PropertyDetailsScreen extends StatefulWidget {
  final String propertyId;

  const PropertyDetailsScreen({super.key, required this.propertyId});

  @override
  _PropertyDetailsScreenState createState() => _PropertyDetailsScreenState();
}

class _PropertyDetailsScreenState extends State<PropertyDetailsScreen> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  late PropertyData propertyData;
  bool isBookmarked = false;
  int currentImageIndex = 0;
  final PageController _pageController = PageController();
  bool isLoading = true;
  String? error;

  // User contact information
  String? userPhone;
  String? userEmail;
  bool isLoadingUserData = false;

  @override
  void initState() {
    super.initState();
    _fetchPropertyDetails();
    _checkIfBookmarked();
  }

  Future<void> _fetchPropertyDetails() async {
    try {
      final propertyDoc =
          await _firestore.collection('listings').doc(widget.propertyId).get();

      if (propertyDoc.exists) {
        final data = propertyDoc.data() as Map<String, dynamic>;
        // Use the correct Firestore field for username: 'name'
        final ownerName = data['name']?.toString() ?? 'Unknown';

        double parseDouble(dynamic value) {
          if (value == null) return 0.0;
          if (value is num) return value.toDouble();
          if (value is String) return double.tryParse(value) ?? 0.0;
          return 0.0;
        }

        int parseInt(dynamic value, {int defaultValue = 0}) {
          if (value == null) return defaultValue;
          if (value is num) return value.toInt();
          if (value is String) return int.tryParse(value) ?? defaultValue;
          return defaultValue;
        }

        Map<String, String> convertPhotos(dynamic photos) {
          if (photos == null) return {};
          if (photos is Map) {
            return photos.map(
              (key, value) => MapEntry(key.toString(), value.toString()),
            );
          }
          return {};
        }

        final convertedData = {
          'title': data['title']?.toString() ?? '',
          'location': data['location']?.toString() ?? '',
          'availableFromDate':
              data['availableFromDate'] != null
                  ? _formatDate(data['availableFromDate'])
                  : '',
          'roomType': data['roomType']?.toString() ?? '',
          'flatSize': data['flatSize']?.toString() ?? '',
          'furnishing': data['furnishing']?.toString() ?? '',
          'bathroom':
              data['hasAttachedBathroom'] == true ? 'Attached' : 'Shared',
          'gender': data['genderComposition']?.toString() ?? '',
          'occupation': data['occupation']?.toString() ?? '',
          'monthlyRent': parseDouble(data['rent']),
          'securityDeposit': parseDouble(data['deposit']),
          'brokerage': parseDouble(data['brokerage']),
          'currentFlatmates': parseInt(
            data['currentFlatmates'],
            defaultValue: 1,
          ),
          'maxFlatmates': parseInt(data['maxFlatmates'], defaultValue: 2),
          'images': convertPhotos(data['uploadedPhotos']),
          'amenities': _getFacilities(data['facilities']),
          'description': data['description']?.toString() ?? '',
          'ownerName': ownerName,
          'preferences': {
            'lookingFor': data['lookingFor']?.toString() ?? '',
            'foodPreference': data['foodPreference']?.toString() ?? '',
            'smokingPolicy': data['smokingPolicy']?.toString() ?? '',
            'drinkingPolicy': data['drinkingPolicy']?.toString() ?? '',
            'guestPolicy': data['guestsPolicy']?.toString() ?? '',
          },
          'uid': data['userId']?.toString(),
          'sharePhoneNumber': data['sharePhoneNumber'] ?? false,
          'contact': data['contact']?.toString() ?? '',
          'latitude': data['latitude']?.toDouble(),
          'longitude': data['longitude']?.toDouble(),
        };

        setState(() {
          propertyData = PropertyData.fromJson(convertedData);
          isLoading = false;
        });

        // Fetch user contact information if they chose to share phone number
        if (propertyData.sharePhoneNumber && propertyData.uid != null) {
          await _fetchUserContactInfo(propertyData.uid!);
        }
      } else {
        setState(() {
          error = 'Property not found';
          isLoading = false;
        });
      }
    } catch (e) {
      setState(() {
        error = 'Error loading property details:  ${e.toString()}';
        isLoading = false;
      });
    }
  }

  Future<void> _fetchUserContactInfo(String userId) async {
    setState(() {
      isLoadingUserData = true;
    });

    try {
      final userDoc = await _firestore.collection('users').doc(userId).get();

      if (userDoc.exists) {
        final userData = userDoc.data() as Map<String, dynamic>;
        setState(() {
          userPhone = userData['phone']?.toString();
          userEmail = userData['email']?.toString();
          isLoadingUserData = false;
        });
      } else {
        setState(() {
          isLoadingUserData = false;
        });
      }
    } catch (e) {
      debugPrint('Error fetching user contact info: $e');
      setState(() {
        isLoadingUserData = false;
      });
    }
  }

  String _formatDate(dynamic date) => DateHelper.formatDate(date);

  List<String> _getFacilities(dynamic facilities) {
    if (facilities == null) return [];

    if (facilities is Map<String, dynamic>) {
      // Filter only the true values and get their keys
      return facilities.entries
          .where((entry) => entry.value == true)
          .map((entry) => entry.key.toString())
          .toList();
    }

    if (facilities is List) {
      // If it's a list, convert all items to strings
      return facilities.map((item) => item.toString()).toList();
    }

    if (facilities is String) {
      // If it's a single string, return it as a single-item list
      return [facilities];
    }

    return [];
  }

  Future<void> _openGoogleMaps() async {
    // Check if user has premium membership (any plan: Express Hunt, Prime Seeker, or Precision Pro)
    final membershipService = MembershipService();
    final hasPremium = await membershipService.hasActiveMembership();

    if (!hasPremium) {
      // Show premium plan prompt
      if (mounted) {
        showModalBottomSheet(
          context: context,
          isScrollControlled: true,
          backgroundColor: Colors.transparent,
          builder: (context) => const PremiumPlanPromptSheet(),
        );
      }
      return;
    }

    String url;

    // Use coordinates if available, otherwise fall back to location text
    if (propertyData.latitude != null && propertyData.longitude != null) {
      url =
          'https://www.google.com/maps/search/?api=1&query=${propertyData.latitude},${propertyData.longitude}';
    } else {
      url =
          'https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent(propertyData.location)}';
    }

    try {
      final Uri mapsUri = Uri.parse(url);
      bool launched = await launchUrl(
        mapsUri,
        mode: LaunchMode.externalApplication,
      );

      if (!launched) {
        // Fallback to web version
        final String googleMapsUrl =
            'https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent(propertyData.location)}';
        final Uri gmapsUri = Uri.parse(googleMapsUrl);
        launched = await launchUrl(
          gmapsUri,
          mode: LaunchMode.externalApplication,
        );
      }

      if (!launched && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not open maps. URL: $url'),
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error opening maps: ${e.toString()}'),
            duration: const Duration(seconds: 2),
          ),
        );
      }
    }
  }

  List<String> get propertyImages =>
      !isLoading ? propertyData.images.values.toList() : [];
  List<String> get amenities => !isLoading ? propertyData.amenities : [];
  String _getInitials(String name) {
    // Trim the name to remove leading and trailing spaces
    final trimmedName = name.trim();
    if (trimmedName.isEmpty) return 'UK';

    // Split by one or more spaces to handle multiple spaces between words
    final parts = trimmedName.split(RegExp(r'\s+'));
    if (parts.length >= 2) {
      // Make sure parts are not empty before accessing their characters
      final firstInitial = parts[0].isNotEmpty ? parts[0][0] : '';
      final secondInitial = parts[1].isNotEmpty ? parts[1][0] : '';
      if (firstInitial.isNotEmpty && secondInitial.isNotEmpty) {
        return '$firstInitial$secondInitial'.toUpperCase();
      }
    }

    // For single names or fallback
    return trimmedName
        .substring(0, trimmedName.length >= 2 ? 2 : 1)
        .toUpperCase();
  }

  Future<void> _toggleBookmark() async {
    final authUser = FirebaseAuth.instance.currentUser;
    if (authUser == null) return;
    final userDoc =
        await FirebaseFirestore.instance
            .collection('users')
            .doc(authUser.uid)
            .get();
    final bookmarks =
        (userDoc.data()?['bookmarkedProperties'] as List?)?.cast<String>() ??
        [];
    final isBookmarkedNow = bookmarks.contains(widget.propertyId);
    if (isBookmarkedNow) {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(authUser.uid)
          .update({
            'bookmarkedProperties': FieldValue.arrayRemove([widget.propertyId]),
          });
    } else {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(authUser.uid)
          .set({
            'bookmarkedProperties': FieldValue.arrayUnion([widget.propertyId]),
          }, SetOptions(merge: true));
    }
    setState(() {
      isBookmarked = !isBookmarked;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          isBookmarkedNow ? 'Removed from wishlist!' : 'Added to wishlist!',
        ),
        duration: const Duration(seconds: 2),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _checkIfBookmarked() async {
    final authUser = FirebaseAuth.instance.currentUser;
    if (authUser == null) return;
    final userDoc =
        await FirebaseFirestore.instance
            .collection('users')
            .doc(authUser.uid)
            .get();
    final bookmarks =
        (userDoc.data()?['bookmarkedProperties'] as List?)?.cast<String>() ??
        [];
    setState(() {
      isBookmarked = bookmarks.contains(widget.propertyId);
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    if (error != null) {
      return Scaffold(body: Center(child: Text(error!)));
    }

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: CustomScrollView(
        slivers: [
          _buildAppBar(context),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(BuddyTheme.spacingMd),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildPropertyHeader(),
                  const SizedBox(height: BuddyTheme.spacingLg),
                  _buildPricingInfo(),
                  const SizedBox(height: BuddyTheme.spacingLg),
                  _buildPropertyDetails(),
                  const SizedBox(height: BuddyTheme.spacingLg),
                  if (propertyData.currentFlatmates > 0 ||
                      propertyData.maxFlatmates > 0 ||
                      propertyData.gender.isNotEmpty ||
                      propertyData.occupation.isNotEmpty) ...[
                    _buildFlatmateInfo(),
                    const SizedBox(height: BuddyTheme.spacingLg),
                  ],
                  if (propertyData.preferences.values.any(
                    (value) => value.isNotEmpty,
                  )) ...[
                    _buildLifestylePreferences(),
                    const SizedBox(height: BuddyTheme.spacingLg),
                  ],
                  if (amenities.isNotEmpty) ...[
                    _buildAmenities(),
                    const SizedBox(height: BuddyTheme.spacingLg),
                  ],
                  if (propertyData.description.isNotEmpty) ...[
                    _buildDescription(),
                    const SizedBox(height: BuddyTheme.spacingLg),
                  ],
                  if (propertyData.ownerName.isNotEmpty) ...[
                    _buildOwnerInfo(),
                    const SizedBox(height: BuddyTheme.spacingMd),
                    // Native ad below lister's name (only for free users)
                    if (MonetizationResolver().shouldShowAds) ...[
                      const PropertyDetailsAdCard(),
                      const SizedBox(height: BuddyTheme.spacingXl),
                    ],
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: _buildBottomActions(),
    );
  }

  Widget _buildAppBar(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final cardColor =
        isDark
            ? Color.alphaBlend(Colors.white.withOpacity(0.06), theme.cardColor)
            : Color.alphaBlend(Colors.black.withOpacity(0.04), theme.cardColor);

    return SliverAppBar(
      expandedHeight: 300,
      pinned: true,
      backgroundColor: cardColor,
      elevation: 0,
      leading: Container(
        margin: const EdgeInsets.all(BuddyTheme.spacingXs),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.9),
          shape: BoxShape.circle,
        ),
        child: IconButton(
          icon: const Icon(
            Icons.arrow_back,
            color: BuddyTheme.textPrimaryColor,
          ),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      actions: [
        Container(
          margin: const EdgeInsets.all(BuddyTheme.spacingXs),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.9),
            shape: BoxShape.circle,
          ),
          child: IconButton(
            icon: Icon(
              isBookmarked ? Icons.bookmark : Icons.bookmark_border,
              color:
                  isBookmarked
                      ? BuddyTheme.primaryColor
                      : BuddyTheme.textPrimaryColor,
            ),
            onPressed: () async {
              await _toggleBookmark();
              HapticFeedback.lightImpact();
            },
          ),
        ),
        Container(
          margin: const EdgeInsets.all(BuddyTheme.spacingXs),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.9),
            shape: BoxShape.circle,
          ),
          child: IconButton(
            icon: const Icon(Icons.share, color: BuddyTheme.textPrimaryColor),
            onPressed: () async {
              final String propertyId = widget.propertyId;
              final String appLink =
                  'https://buddyapp.page.link/property?type=room&id=$propertyId';
              final String playStoreUrl =
                  'https://play.google.com/store/apps/details?id=com.yourcompany.buddy';
              final String shareText =
                  'Check out this property: ${propertyData.title}\nLocation: ${propertyData.location}\n\nView details: $appLink\n\nDon\'t have the app? Download here: $playStoreUrl';
              await Share.share(shareText, subject: propertyData.title);
            },
          ),
        ),
        Container(
          margin: const EdgeInsets.all(BuddyTheme.spacingXs),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.9),
            shape: BoxShape.circle,
          ),
          child: IconButton(
            icon: const Icon(
              Icons.flag_outlined,
              color: BuddyTheme.textPrimaryColor,
            ),
            tooltip: 'Report',
            onPressed: () {
              showReportDialog(context, 'listing', widget.propertyId);
            },
          ),
        ),
      ],
      flexibleSpace: FlexibleSpaceBar(
        background: Stack(
          children: [
            GestureDetector(
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder:
                        (context) => FullScreenImageGallery(
                          images: propertyImages,
                          initialIndex: currentImageIndex,
                        ),
                  ),
                );
              },
              child: PageView.builder(
                controller: _pageController,
                onPageChanged: (index) {
                  setState(() {
                    currentImageIndex = index;
                  });
                },
                itemCount: propertyImages.length,
                itemBuilder: (context, index) {
                  return Container(
                    decoration: BoxDecoration(
                      image: DecorationImage(
                        image: NetworkImage(propertyImages[index]),
                        fit: BoxFit.cover,
                      ),
                    ),
                  );
                },
              ),
            ),
            Positioned(
              bottom: BuddyTheme.spacingMd,
              left: 0,
              right: 0,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children:
                    propertyImages.asMap().entries.map((entry) {
                      return Container(
                        width: 8.0,
                        height: 8.0,
                        margin: const EdgeInsets.symmetric(horizontal: 2.0),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color:
                              currentImageIndex == entry.key
                                  ? Colors.white
                                  : Colors.white.withOpacity(0.4),
                        ),
                      );
                    }).toList(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPropertyHeader() {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final cardColor =
        isDark
            ? Color.alphaBlend(Colors.white.withOpacity(0.06), theme.cardColor)
            : Color.alphaBlend(Colors.black.withOpacity(0.04), theme.cardColor);
    final textPrimary = theme.textTheme.bodyLarge?.color ?? Colors.black;
    final textSecondary = theme.textTheme.bodyMedium?.color ?? Colors.black54;
    return Container(
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(BuddyTheme.borderRadiusMd),
        border: Border.all(
          color: isDark ? Colors.grey[800]! : Colors.grey[200]!,
        ),
      ),
      padding: const EdgeInsets.all(BuddyTheme.spacingMd),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            propertyData.title,
            style: TextStyle(
              fontSize: BuddyTheme.fontSizeXl,
              fontWeight: FontWeight.bold,
              color: textPrimary,
            ),
          ),
          const SizedBox(height: BuddyTheme.spacingXs),
          Row(
            children: [
              Icon(
                Icons.location_on,
                size: BuddyTheme.iconSizeSm,
                color: textSecondary,
              ),
              const SizedBox(width: BuddyTheme.spacingXs),
              Expanded(
                child: Text(
                  propertyData.location,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: textSecondary,
                    fontSize: BuddyTheme.fontSizeMd,
                  ),
                ),
              ),
              if (propertyData.latitude != null &&
                  propertyData.longitude != null)
                GestureDetector(
                  onTap: _openGoogleMaps,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: BuddyTheme.spacingSm,
                      vertical: BuddyTheme.spacingXs,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: BuddyTheme.spacingSm),
          Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: BuddyTheme.spacingSm,
                    vertical: BuddyTheme.spacingXs,
                  ),
                  decoration: BoxDecoration(
                    color: BuddyTheme.successColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(
                      BuddyTheme.borderRadiusSm,
                    ),
                  ),
                  child: Text(
                    propertyData.availableFrom.isEmpty
                        ? 'Available Now'
                        : 'Available from ${propertyData.availableFrom}',
                    style: TextStyle(
                      fontSize: BuddyTheme.fontSizeSm,
                      color: BuddyTheme.successColor,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              if (propertyData.latitude != null &&
                  propertyData.longitude != null) ...[
                const SizedBox(width: BuddyTheme.spacingMd),
                GestureDetector(
                  onTap: _openGoogleMaps,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: BuddyTheme.spacingSm,
                      vertical: BuddyTheme.spacingXs,
                    ),
                    decoration: BoxDecoration(
                      color: BuddyTheme.primaryColor,
                      borderRadius: BorderRadius.circular(
                        BuddyTheme.borderRadiusSm,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.map,
                          size: BuddyTheme.iconSizeSm,
                          color: Colors.white,
                        ),
                        const SizedBox(width: BuddyTheme.spacingXs),
                        const Text(
                          'View on Map',
                          style: TextStyle(
                            fontSize: BuddyTheme.fontSizeXs,
                            color: Colors.white,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPricingInfo() {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final textColor = isDark ? Colors.white : BuddyTheme.textPrimaryColor;
    final subTextColor =
        isDark ? Colors.white70 : BuddyTheme.textSecondaryColor;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Pricing Details',
          style: TextStyle(
            fontSize: BuddyTheme.fontSizeLg,
            fontWeight: FontWeight.bold,
            color: textColor,
          ),
        ),
        const SizedBox(height: BuddyTheme.spacingMd),
        Row(
          children: [
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: BuddyTheme.primaryColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(
                    BuddyTheme.borderRadiusMd,
                  ),
                ),
                padding: const EdgeInsets.all(BuddyTheme.spacingMd),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Monthly Rent',
                      style: TextStyle(
                        fontSize: BuddyTheme.fontSizeSm,
                        color: subTextColor,
                      ),
                    ),
                    const SizedBox(height: BuddyTheme.spacingXs),
                    Text(
                      '₹${propertyData.monthlyRent.toStringAsFixed(0)}',
                      style: const TextStyle(
                        fontSize: BuddyTheme.fontSizeLg,
                        fontWeight: FontWeight.bold,
                        color: BuddyTheme.primaryColor,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: BuddyTheme.spacingMd),
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: BuddyTheme.accentColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(
                    BuddyTheme.borderRadiusMd,
                  ),
                ),
                padding: const EdgeInsets.all(BuddyTheme.spacingMd),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Security Deposit',
                      style: TextStyle(
                        fontSize: BuddyTheme.fontSizeSm,
                        color: subTextColor,
                      ),
                    ),
                    const SizedBox(height: BuddyTheme.spacingXs),
                    Text(
                      '₹${propertyData.securityDeposit.toStringAsFixed(0)}',
                      style: const TextStyle(
                        fontSize: BuddyTheme.fontSizeLg,
                        fontWeight: FontWeight.bold,
                        color: BuddyTheme.accentColor,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        if (propertyData.brokerage > 0) ...[
          const SizedBox(height: BuddyTheme.spacingMd),
          Center(
            child: Container(
              width: MediaQuery.of(context).size.width * 0.45,
              decoration: BoxDecoration(
                color: BuddyTheme.secondaryColor.withOpacity(0.1),
                borderRadius: BorderRadius.circular(BuddyTheme.borderRadiusMd),
              ),
              padding: const EdgeInsets.all(BuddyTheme.spacingMd),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Brokerage',
                    style: TextStyle(
                      fontSize: BuddyTheme.fontSizeSm,
                      color: subTextColor,
                    ),
                  ),
                  const SizedBox(height: BuddyTheme.spacingXs),
                  Text(
                    '₹${propertyData.brokerage.toStringAsFixed(0)}',
                    style: const TextStyle(
                      fontSize: BuddyTheme.fontSizeLg,
                      fontWeight: FontWeight.bold,
                      color: BuddyTheme.secondaryColor,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildPropertyDetails() {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final cardColor = isDark ? const Color(0xFF1A1A1A) : theme.cardColor;
    final borderColor = isDark ? Colors.grey[800]! : Colors.grey[200]!;
    final textPrimary = theme.textTheme.bodyLarge?.color ?? Colors.black;
    final textSecondary =
        theme.textTheme.bodyMedium?.color?.withOpacity(0.7) ?? Colors.black54;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Property Details',
          style: TextStyle(
            fontSize: BuddyTheme.fontSizeLg,
            fontWeight: FontWeight.bold,
            color: textPrimary,
          ),
        ),
        const SizedBox(height: BuddyTheme.spacingMd),
        Row(
          children: [
            if (propertyData.roomType.isNotEmpty)
              Expanded(
                child: _buildInfoCard(
                  icon: Icons.bed,
                  title: 'Room Type',
                  value: propertyData.roomType,
                  iconColor: BuddyTheme.primaryColor,
                ),
              ),
            if (propertyData.roomType.isNotEmpty &&
                propertyData.flatSize.isNotEmpty)
              const SizedBox(width: BuddyTheme.spacingMd),
            if (propertyData.flatSize.isNotEmpty)
              Expanded(
                child: _buildInfoCard(
                  icon: Icons.home,
                  title: 'Flat Size',
                  value: propertyData.flatSize,
                  iconColor: BuddyTheme.accentColor,
                ),
              ),
          ],
        ),
        const SizedBox(height: BuddyTheme.spacingMd),
        Row(
          children: [
            if (propertyData.furnishing.isNotEmpty)
              Expanded(
                child: _buildInfoCard(
                  icon: Icons.chair,
                  title: 'Furnishing',
                  value: propertyData.furnishing,
                  iconColor: BuddyTheme.secondaryColor,
                ),
              ),
            if (propertyData.furnishing.isNotEmpty &&
                propertyData.bathroom.isNotEmpty)
              const SizedBox(width: BuddyTheme.spacingMd),
            if (propertyData.bathroom.isNotEmpty)
              Expanded(
                child: _buildInfoCard(
                  icon: Icons.bathtub,
                  title: 'Bathroom',
                  value: propertyData.bathroom,
                  iconColor: BuddyTheme.primaryColor,
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildFlatmateInfo() {
    final theme = Theme.of(context);
    final textPrimary = theme.textTheme.bodyLarge?.color ?? Colors.black;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Flatmate Information',
          style: TextStyle(
            fontSize: BuddyTheme.fontSizeLg,
            fontWeight: FontWeight.bold,
            color: textPrimary,
          ),
        ),
        const SizedBox(height: BuddyTheme.spacingMd),
        Row(
          children: [
            Expanded(
              child: _buildInfoCard(
                icon: Icons.people,
                title: 'Current Flatmates',
                value: propertyData.currentFlatmates.toString(),
                iconColor: BuddyTheme.primaryColor,
              ),
            ),
            const SizedBox(width: BuddyTheme.spacingMd),
            Expanded(
              child: _buildInfoCard(
                icon: Icons.group,
                title: 'Max Flatmates',
                value: propertyData.maxFlatmates.toString(),
                iconColor: BuddyTheme.accentColor,
              ),
            ),
          ],
        ),
        const SizedBox(height: BuddyTheme.spacingMd),
        Row(
          children: [
            if (propertyData.gender.isNotEmpty)
              Expanded(
                child: _buildInfoCard(
                  icon: Icons.wc,
                  title: 'Gender',
                  value: propertyData.gender,
                  iconColor: BuddyTheme.secondaryColor,
                ),
              ),
            if (propertyData.gender.isNotEmpty &&
                propertyData.occupation.isNotEmpty)
              const SizedBox(width: BuddyTheme.spacingMd),
            if (propertyData.occupation.isNotEmpty)
              Expanded(
                child: _buildInfoCard(
                  icon: Icons.work,
                  title: 'Occupation',
                  value: propertyData.occupation,
                  iconColor: BuddyTheme.primaryColor,
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildLifestylePreferences() {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final cardColor =
        isDark
            ? Color.alphaBlend(Colors.white.withOpacity(0.06), theme.cardColor)
            : Color.alphaBlend(Colors.black.withOpacity(0.04), theme.cardColor);
    final textPrimary = theme.textTheme.bodyLarge?.color ?? Colors.black;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Lifestyle Preferences',
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.bold,
            color: textPrimary,
          ),
        ),
        const SizedBox(height: BuddyTheme.spacingMd),
        Container(
          decoration: BoxDecoration(
            color: cardColor,
            borderRadius: BorderRadius.circular(BuddyTheme.borderRadiusMd),
            border: Border.all(
              color: isDark ? Colors.grey[800]! : Colors.grey[200]!,
            ),
          ),
          padding: const EdgeInsets.all(BuddyTheme.spacingMd),
          child: Column(
            children: [
              if (propertyData.preferences['lookingFor']?.isNotEmpty ?? false)
                _buildPreferenceRow(
                  Icons.person_search,
                  'Looking For',
                  propertyData.preferences['lookingFor']!,
                ),
              if (propertyData.preferences['lookingFor']?.isNotEmpty ?? false)
                if (propertyData.preferences['foodPreference']?.isNotEmpty ??
                    false)
                  _buildPreferenceRow(
                    Icons.restaurant,
                    'Food Preference',
                    propertyData.preferences['foodPreference']!,
                  ),
              if (propertyData.preferences['foodPreference']?.isNotEmpty ??
                  false)
                if (propertyData.preferences['smokingPolicy']?.isNotEmpty ??
                    false)
                  _buildPreferenceRow(
                    Icons.smoking_rooms,
                    'Smoking Policy',
                    propertyData.preferences['smokingPolicy']!,
                  ),
              if (propertyData.preferences['smokingPolicy']?.isNotEmpty ??
                  false)
                if (propertyData.preferences['drinkingPolicy']?.isNotEmpty ??
                    false)
                  _buildPreferenceRow(
                    Icons.local_bar,
                    'Drinking Policy',
                    propertyData.preferences['drinkingPolicy']!,
                  ),
              if (propertyData.preferences['drinkingPolicy']?.isNotEmpty ??
                  false)
                if (propertyData.preferences['guestPolicy']?.isNotEmpty ??
                    false)
                  _buildPreferenceRow(
                    Icons.people_outline,
                    'Guest Policy',
                    propertyData.preferences['guestPolicy']!,
                  ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildAmenities() {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final cardColor =
        isDark
            ? Color.alphaBlend(Colors.white.withOpacity(0.06), theme.cardColor)
            : Color.alphaBlend(Colors.black.withOpacity(0.04), theme.cardColor);
    final textPrimary = theme.textTheme.bodyLarge?.color ?? Colors.black;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Facilities & Amenities',
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.bold,
            color: textPrimary,
          ),
        ),
        const SizedBox(height: BuddyTheme.spacingMd),
        Container(
          width: double.infinity,
          decoration: BoxDecoration(
            color: cardColor,
            borderRadius: BorderRadius.circular(BuddyTheme.borderRadiusMd),
            border: Border.all(
              color: isDark ? Colors.grey[800]! : Colors.grey[200]!,
            ),
          ),
          padding: const EdgeInsets.all(BuddyTheme.spacingMd),
          child: Wrap(
            spacing: BuddyTheme.spacingXs,
            runSpacing: BuddyTheme.spacingXs,
            children:
                amenities.map((amenity) {
                  return Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: BuddyTheme.spacingSm,
                      vertical: BuddyTheme.spacingXs,
                    ),
                    decoration: BoxDecoration(
                      color: BuddyTheme.primaryColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(
                        BuddyTheme.borderRadiusSm,
                      ),
                      border: Border.all(
                        color: BuddyTheme.primaryColor.withOpacity(0.2),
                      ),
                    ),
                    child: Text(
                      amenity,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontSize: BuddyTheme.fontSizeSm,
                        color: BuddyTheme.primaryColor,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  );
                }).toList(),
          ),
        ),
      ],
    );
  }

  Widget _buildDescription() {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final cardColor =
        isDark
            ? Color.alphaBlend(Colors.white.withOpacity(0.06), theme.cardColor)
            : Color.alphaBlend(Colors.black.withOpacity(0.04), theme.cardColor);
    final textPrimary = theme.textTheme.bodyLarge?.color ?? Colors.black;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Description',
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.bold,
            color: textPrimary,
          ),
        ),
        const SizedBox(height: BuddyTheme.spacingMd),
        Container(
          decoration: BoxDecoration(
            color: cardColor,
            borderRadius: BorderRadius.circular(BuddyTheme.borderRadiusMd),
            border: Border.all(
              color: isDark ? Colors.grey[800]! : Colors.grey[200]!,
            ),
          ),
          padding: const EdgeInsets.all(BuddyTheme.spacingMd),
          width: double.infinity,
          child: Text(
            propertyData.description,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontSize: BuddyTheme.fontSizeMd,
              color: textPrimary,
              height: 1.5,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildOwnerInfo() {
    final String ownerName =
        propertyData.ownerName.isNotEmpty ? propertyData.ownerName : 'Unknown';

    return ListedByCard(name: ownerName);
  }

  Widget _buildBottomActions() {
    return ListingBottomActionBar(
      phone: propertyData.phone,
      otherUserId: propertyData.uid,
      otherUserName:
          propertyData.ownerName.isEmpty ? 'User' : propertyData.ownerName,
    );
  }

  Widget _buildInfoCard({
    required IconData icon,
    required String title,
    required String value,
    required Color iconColor,
  }) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final cardColor =
        isDark
            ? Color.alphaBlend(Colors.white.withOpacity(0.06), theme.cardColor)
            : Color.alphaBlend(Colors.black.withOpacity(0.04), theme.cardColor);
    final textPrimary = theme.textTheme.bodyLarge?.color ?? Colors.black;
    final textSecondary = theme.textTheme.bodyMedium?.color ?? Colors.black54;

    return Container(
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(BuddyTheme.borderRadiusMd),
        border: Border.all(
          color: isDark ? Colors.grey[800]! : Colors.grey[200]!,
        ),
      ),
      padding: const EdgeInsets.all(BuddyTheme.spacingMd),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(BuddyTheme.spacingXs),
            decoration: BoxDecoration(
              color: iconColor.withOpacity(0.1),
              borderRadius: BorderRadius.circular(BuddyTheme.borderRadiusSm),
            ),
            child: Icon(icon, color: iconColor, size: BuddyTheme.iconSizeMd),
          ),
          const SizedBox(height: BuddyTheme.spacingXs),
          Text(
            title,
            style: theme.textTheme.bodySmall?.copyWith(
              fontSize: BuddyTheme.fontSizeXs,
              color: textSecondary,
            ),
          ),
          const SizedBox(height: BuddyTheme.spacingXxs),
          Text(
            value,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w600,
              color: textPrimary,
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _buildPreferenceRow(IconData icon, String title, String value) {
    final theme = Theme.of(context);
    final textPrimary = theme.textTheme.bodyLarge?.color ?? Colors.black;
    final textSecondary = theme.textTheme.bodyMedium?.color ?? Colors.black54;

    return Padding(
      padding: const EdgeInsets.only(bottom: BuddyTheme.spacingSm),
      child: Row(
        children: [
          Icon(
            icon,
            color: BuddyTheme.primaryColor,
            size: BuddyTheme.iconSizeMd,
          ),
          const SizedBox(width: BuddyTheme.spacingMd),
          Expanded(
            child: Text(
              title,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.bold,
                color: textPrimary,
              ),
            ),
          ),
          Flexible(
            child: Text(
              value,
              style: theme.textTheme.bodyMedium?.copyWith(color: textSecondary),
              textAlign: TextAlign.right,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }
}
