import 'dart:ui' show FontFeature, ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:share_plus/share_plus.dart';
import 'package:buddy/services/membership_service.dart';
import 'package:buddy/widgets/premium_plan_prompt_sheet.dart';
import 'package:buddy/widgets/report_dialog.dart';
import 'package:buddy/widgets/property_details_ad_card.dart';
import 'package:buddy/services/monetization_resolver.dart';
import 'package:buddy/widgets/common/listing_bottom_action_bar.dart';
import 'package:buddy/widgets/common/full_screen_image_gallery.dart';
import 'package:buddy/widgets/common/room_ui.dart';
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
    _scroll.addListener(_onScroll);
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

        if (!mounted) return;
        setState(() {
          propertyData = PropertyData.fromJson(convertedData);
          _photos = roomPhotos(data);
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

  /// Photo URLs read the same way as the Rooms list (handles every stored
  /// format of uploadedPhotos).
  List<String> _photos = [];
  List<String> get propertyImages => !isLoading ? _photos : [];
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
    if (!mounted) return;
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
    if (!mounted) return;
    setState(() {
      isBookmarked = bookmarks.contains(widget.propertyId);
    });
  }

  // ---------------------------------------------------------------------------
  // UI (iOS-style dark design)
  // ---------------------------------------------------------------------------

  static const double _heroHeight = 400;
  final ScrollController _scroll = ScrollController();
  final ValueNotifier<bool> _barSolid = ValueNotifier(false);

  void _onScroll() {
    final solid = _scroll.hasClients && _scroll.offset > _heroHeight - 120;
    if (solid != _barSolid.value) _barSolid.value = solid;
  }

  Future<void> _shareListing() async {
    final String appLink =
        'https://buddyapp.page.link/property?type=room&id=${widget.propertyId}';
    const String playStoreUrl =
        'https://play.google.com/store/apps/details?id=com.yourcompany.buddy';
    final String shareText =
        'Check out this property: ${propertyData.title}\nLocation: ${propertyData.location}\n\nView details: $appLink\n\nDon\'t have the app? Download here: $playStoreUrl';
    await Share.share(shareText, subject: propertyData.title);
  }

  void _openGallery(int index) {
    if (propertyImages.isEmpty) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder:
            (context) => FullScreenImageGallery(
              images: propertyImages,
              initialIndex: index,
            ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return const Scaffold(
        backgroundColor: RoomUi.bg,
        body: Center(child: CircularProgressIndicator()),
      );
    }

    if (error != null) {
      return Scaffold(
        backgroundColor: RoomUi.bg,
        appBar: AppBar(backgroundColor: RoomUi.bg),
        body: Center(
          child: Text(error!, style: const TextStyle(color: Colors.white)),
        ),
      );
    }

    final topInset = MediaQuery.of(context).padding.top;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: const Color(0xFF121214),
      ),
      child: Scaffold(
        backgroundColor: RoomUi.bg,
        body: Stack(
          children: [
            CustomScrollView(
              controller: _scroll,
              slivers: [
                SliverToBoxAdapter(child: _buildHero()),
                SliverToBoxAdapter(child: _buildBody()),
              ],
            ),
            _buildTopBar(topInset),
          ],
        ),
        bottomNavigationBar: ListingBottomActionBar(
          phone: propertyData.phone,
          otherUserId: propertyData.uid,
          otherUserName:
              propertyData.ownerName.isEmpty ? 'User' : propertyData.ownerName,
          price:
              propertyData.monthlyRent > 0
                  ? RoomUi.rupees(propertyData.monthlyRent)
                  : 'Rent on request',
        ),
      ),
    );
  }

  Widget _buildHero() {
    return SizedBox(
      height: _heroHeight,
      child: Stack(
        fit: StackFit.expand,
        children: [
          RoomPhotoPager(
            images: propertyImages,
            height: _heroHeight,
            dotsBottom: 40,
            onTap: _openGallery,
            onPageChanged: (i) => currentImageIndex = i,
          ),
          // Darken the top so the buttons stay readable on bright photos.
          const Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: 130,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0x99000000), Color(0x00000000)],
                  ),
                ),
              ),
            ),
          ),
          // Rounded sheet edge that overlaps the photo.
          const Positioned(
            left: 0,
            right: 0,
            bottom: -1,
            height: 29,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: RoomUi.bg,
                borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTopBar(double topInset) {
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      height: topInset + 54,
      child: ValueListenableBuilder<bool>(
        valueListenable: _barSolid,
        builder: (context, solid, _) {
          return Stack(
            fit: StackFit.expand,
            children: [
              IgnorePointer(
                child: AnimatedOpacity(
                  opacity: solid ? 1 : 0,
                  duration: const Duration(milliseconds: 220),
                  child: ClipRect(
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
                      child: Container(
                        decoration: const BoxDecoration(
                          color: Color(0xE0000000),
                          border: Border(
                            bottom: BorderSide(
                              color: RoomUi.separator,
                              width: 0.5,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(18, topInset + 4, 18, 6),
                child: Row(
                  children: [
                    GlassButtonGroup(
                      children: [
                        GlassIconButton(
                          icon: Icons.arrow_back_ios_new_rounded,
                          tooltip: 'Back',
                          onPressed: () => Navigator.pop(context),
                        ),
                      ],
                    ),
                    Expanded(
                      child: AnimatedOpacity(
                        opacity: solid ? 1 : 0,
                        duration: const Duration(milliseconds: 220),
                        child: AnimatedSlide(
                          offset: solid ? Offset.zero : const Offset(0, 0.15),
                          duration: const Duration(milliseconds: 220),
                          child: ExcludeSemantics(
                            child: Text(
                              propertyData.title,
                              textAlign: TextAlign.center,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: RoomUi.body.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    GlassButtonGroup(
                      children: [
                        GlassIconButton(
                          icon:
                              isBookmarked
                                  ? Icons.bookmark_rounded
                                  : Icons.bookmark_border_rounded,
                          color: isBookmarked ? RoomUi.tint : Colors.white,
                          tooltip:
                              isBookmarked
                                  ? 'Remove bookmark'
                                  : 'Bookmark this room',
                          onPressed: () async {
                            HapticFeedback.lightImpact();
                            await _toggleBookmark();
                          },
                        ),
                        GlassIconButton(
                          icon: Icons.ios_share_rounded,
                          tooltip: 'Share',
                          onPressed: _shareListing,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildBody() {
    final p = propertyData;
    final prefs = p.preferences;
    String pref(String k) => (prefs[k] ?? '').trim();

    final lookingFor = pref('lookingFor');
    final lookingForLabel =
        const {'male': 'Men', 'female': 'Women', 'any': 'Anyone'}[lookingFor
            .toLowerCase()] ??
        lookingFor;
    final food = pref('foodPreference');
    final rules = <Widget>[
      if (food.isNotEmpty)
        _row(
          Icons.restaurant_outlined,
          'Food',
          food.toLowerCase().contains("doesn't") ? 'No preference' : food,
        ),
      if (pref('smokingPolicy').isNotEmpty)
        _row(Icons.smoking_rooms_outlined, 'Smoking', pref('smokingPolicy')),
      if (pref('drinkingPolicy').isNotEmpty)
        _row(Icons.local_bar_outlined, 'Drinking', pref('drinkingPolicy')),
      if (pref('guestPolicy').isNotEmpty)
        _row(Icons.people_outline, 'Guests', pref('guestPolicy')),
    ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Title
          OwnerVerified(
            userId: p.uid,
            builder:
                (context, verified) => Text.rich(
                  TextSpan(
                    text: p.title,
                    children: [
                      if (verified)
                        const WidgetSpan(
                          alignment: PlaceholderAlignment.middle,
                          child: Padding(
                            padding: EdgeInsets.only(left: 7),
                            child: VerifiedSeal(size: 22),
                          ),
                        ),
                    ],
                  ),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 26,
                    height: 32 / 26,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.5,
                  ),
                ),
          ),
          // Location + map link
          InkWell(
            onTap: _openGoogleMaps,
            borderRadius: BorderRadius.circular(8),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      p.location,
                      style: RoomUi.secondary.copyWith(fontSize: 16),
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Text(
                    'View on map',
                    style: TextStyle(color: RoomUi.tint, fontSize: 16),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          _card(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: RoomFactsStrip(
              room: {
                'roomType': p.roomType,
                'flatSize': p.flatSize,
                'genderComposition': p.gender,
                'availableFromDate': p.availableFrom,
              },
            ),
          ),

          _section('Cost'),
          _group([
            _row(null, 'Monthly rent', RoomUi.rupees(p.monthlyRent)),
            if (p.securityDeposit > 0)
              _row(null, 'Security deposit', RoomUi.rupees(p.securityDeposit)),
            if (p.brokerage > 0)
              _row(null, 'Brokerage', RoomUi.rupees(p.brokerage)),
          ]),

          if (p.maxFlatmates > 0 ||
              lookingFor.isNotEmpty ||
              p.occupation.isNotEmpty) ...[
            _section('Flatmates'),
            _group([
              if (p.maxFlatmates > 0) _flatmateSpots(),
              if (lookingFor.isNotEmpty)
                _row(
                  Icons.person_add_alt_outlined,
                  'Looking for',
                  lookingForLabel,
                ),
              if (p.occupation.isNotEmpty)
                _row(Icons.work_outline, 'Occupation', p.occupation),
            ]),
          ],

          if (p.furnishing.isNotEmpty || p.bathroom.isNotEmpty) ...[
            _section('The flat'),
            _group([
              if (p.furnishing.isNotEmpty)
                _row(Icons.weekend_outlined, 'Furnishing', p.furnishing),
              if (p.bathroom.isNotEmpty)
                _row(Icons.bathtub_outlined, 'Bathroom', p.bathroom),
            ]),
          ],

          if (amenities.isNotEmpty) ...[
            _section('Amenities'),
            _card(
              padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
              child: LayoutBuilder(
                builder: (context, c) {
                  final w = (c.maxWidth - 8) / 2;
                  return Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      for (final a in amenities)
                        SizedBox(
                          width: w,
                          height: 42,
                          child: Row(
                            children: [
                              Icon(
                                RoomUi.amenityIcon(a),
                                size: 22,
                                color: RoomUi.label2,
                              ),
                              const SizedBox(width: 11),
                              Expanded(
                                child: Text(
                                  RoomUi.sentence(a),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: RoomUi.body.copyWith(fontSize: 16),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
          ],

          if (rules.isNotEmpty) ...[_section('House rules'), _group(rules)],

          _section('Listed by'),
          _card(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 25,
                  backgroundColor: const Color(0xFF3A3A3C),
                  child: Text(
                    _getInitials(
                      p.ownerName.isNotEmpty ? p.ownerName : 'Unknown',
                    ),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 19,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        p.ownerName.isNotEmpty ? p.ownerName : 'Unknown',
                        style: RoomUi.body.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      OwnerVerified(
                        userId: p.uid,
                        builder:
                            (context, verified) => Row(
                              children: [
                                if (verified) ...[
                                  const VerifiedSeal(size: 15),
                                  const SizedBox(width: 5),
                                ],
                                Text(
                                  verified
                                      ? 'Verified owner'
                                      : 'Not verified yet',
                                  style: RoomUi.secondary.copyWith(
                                    fontSize: 14,
                                  ),
                                ),
                              ],
                            ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          if (MonetizationResolver().shouldShowAds) ...[
            const SizedBox(height: 24),
            const PropertyDetailsAdCard(),
          ],

          const SizedBox(height: 18),
          Center(
            child: TextButton(
              onPressed:
                  () => showReportDialog(context, 'listing', widget.propertyId),
              style: TextButton.styleFrom(
                foregroundColor: RoomUi.destructive,
                minimumSize: const Size(44, 44),
              ),
              child: const Text(
                'Report this listing',
                style: TextStyle(fontSize: 15),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _flatmateSpots() {
    final p = propertyData;
    final max = p.maxFlatmates.clamp(1, 6);
    final current = p.currentFlatmates.clamp(0, max);
    final open = (p.maxFlatmates - p.currentFlatmates).clamp(0, 99);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      child: Row(
        children: [
          ExcludeSemantics(
            child: Row(
              children: [
                for (int i = 0; i < max; i++)
                  Padding(
                    padding: EdgeInsets.only(left: i == 0 ? 0 : 6),
                    child:
                        i < current
                            ? const CircleAvatar(
                              radius: 18,
                              backgroundColor: RoomUi.button,
                              child: Icon(
                                Icons.person_outline,
                                size: 19,
                                color: Colors.white,
                              ),
                            )
                            : const SizedBox(
                              width: 36,
                              height: 36,
                              child: CustomPaint(
                                painter: DashedCirclePainter(Color(0x5CEBEBF5)),
                                child: Icon(
                                  Icons.person_outline,
                                  size: 19,
                                  color: Color(0x80EBEBF5),
                                ),
                              ),
                            ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$open ${open == 1 ? 'spot' : 'spots'} open',
                  style: RoomUi.body.copyWith(fontWeight: FontWeight.w600),
                ),
                Text(
                  p.currentFlatmates > 0
                      ? '${p.currentFlatmates} of ${p.maxFlatmates} living here'
                      : 'No one living here yet',
                  style: RoomUi.secondary.copyWith(fontSize: 14),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _section(String title) => Padding(
    padding: const EdgeInsets.only(top: 32, bottom: 10),
    child: Semantics(
      header: true,
      child: Text(title, style: RoomUi.sectionTitle),
    ),
  );

  Widget _card({required Widget child, EdgeInsetsGeometry? padding}) =>
      Container(
        width: double.infinity,
        padding: padding,
        decoration: BoxDecoration(
          color: RoomUi.card,
          borderRadius: BorderRadius.circular(20),
        ),
        child: child,
      );

  /// A card of rows separated by inset hairlines.
  Widget _group(List<Widget> rows) => _card(
    child: Column(
      children: [
        for (int i = 0; i < rows.length; i++) ...[
          if (i > 0)
            const Divider(
              height: 0.5,
              thickness: 0.5,
              indent: 16,
              color: RoomUi.separator,
            ),
          rows[i],
        ],
      ],
    ),
  );

  Widget _row(IconData? icon, String label, String value) => ConstrainedBox(
    constraints: const BoxConstraints(minHeight: 50),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      child: Row(
        children: [
          if (icon != null) ...[
            Icon(icon, size: 22, color: RoomUi.label2),
            const SizedBox(width: 12),
          ],
          Expanded(child: Text(label, style: RoomUi.body)),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              RoomUi.sentence(value),
              textAlign: TextAlign.right,
              style: RoomUi.body.copyWith(
                color: RoomUi.label2,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    ),
  );

  @override
  void dispose() {
    _scroll.dispose();
    _barSolid.dispose();
    _pageController.dispose();
    super.dispose();
  }
}
