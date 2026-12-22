import 'package:buddy/api/map_location_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:buddy/config/theme.dart';
import 'package:buddy/config/admin_config.dart';
import 'package:buddy/screens/chat/chat_list_screen.dart';
import 'package:buddy/screens/profile/profile_page.dart';
import 'package:buddy/screens/listings/need_room_page.dart';
import 'package:buddy/screens/listings/need_flatmate_page.dart';
import 'package:buddy/widgets/action_sheet.dart';
import 'package:buddy/widgets/ios_tab_bar.dart';
import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:cached_network_image/cached_network_image.dart';
import 'package:shimmer/shimmer.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'dart:async';
import 'package:buddy/services/firebase_storage_service.dart';
import 'dart:io';
import 'package:image_picker/image_picker.dart';
import 'package:buddy/screens/listings/hostel_pg_page.dart';
import 'package:buddy/screens/listings/service_page.dart';
import 'package:buddy/screens/home/features_map_search_page.dart';
import 'package:buddy/screens/payment/premium_plans_page.dart';
import 'package:buddy/services/performance_monitor_service.dart';
import 'package:buddy/widgets/sponsored_native_ad_card.dart';
import 'package:buddy/services/monetization_resolver.dart';
import 'package:buddy/services/membership_service.dart';
import 'package:buddy/models/saved_search.dart';
import 'package:buddy/services/saved_search_service.dart';

class HomePage extends StatefulWidget {
  final void Function(int)? onTabChange;
  final ValueChanged<bool>? onBannersLoadedChanged;

  const HomePage({super.key, this.onTabChange, this.onBannersLoadedChanged});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage>
    with AutomaticKeepAliveClientMixin {
  final ScrollController _scrollController = ScrollController();

  final PerformanceMonitorService _performanceMonitor =
      PerformanceMonitorService();
  final MembershipService _membershipService = MembershipService();
  String _userName = '';
  String? _profileImageUrl;
  bool _isAdmin = false;
  List<Map<String, dynamic>> _banners = [];
  bool _bannersLoaded = false;
  bool _hasPro = false; // Precision Pro only (for Pin Search)
  bool _hasAnyPremium = false; // Any premium plan (for ad hiding)
  bool _loadingPro = true;
  int _currentBannerIndex = 0;
  Timer? _bannerTimer;

  @override
  void initState() {
    super.initState();
    _loadUserName();
    _loadProfileImage();
    _checkAdmin();
    _loadBanners();
    _checkProPlan();
    _startBannerRotation();
  }

  Future<void> _loadProfileImage() async {
    _performanceMonitor.startOperation('load_profile_image');
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      final doc =
          await FirebaseFirestore.instance
              .collection('users')
              .doc(user.uid)
              .get();
      setState(() {
        _profileImageUrl = doc.data()?['profileImageUrl'] ?? user.photoURL;
      });
    }
    _performanceMonitor.stopOperation('load_profile_image');
  }

  Future<void> _loadUserName() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      final doc =
          await FirebaseFirestore.instance
              .collection('users')
              .doc(user.uid)
              .get();
      if (!mounted) return;
      final data = doc.data();
      final name =
          (data?['username'] ?? data?['name'] ?? user.displayName ?? '')
              .toString()
              .trim();
      setState(() {
        _userName = name;
      });
    }
  }

  Future<void> _checkAdmin() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    try {
      final docRef = FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid);
      final doc = await docRef.get();
      final isOwner = isOwnerAdmin(user);
      // Owner account: make sure its user doc is marked admin so Cloud
      // Functions (which check accountStatus) also treat it as admin.
      if (isOwner && doc.exists && doc.data()?['accountStatus'] != 'admin') {
        await docRef.update({'accountStatus': 'admin'});
      }
      if (!mounted) return;
      setState(() {
        _isAdmin =
            isOwner || (doc.exists && doc.data()?['accountStatus'] == 'admin');
      });
    } catch (e) {
      debugPrint('Error checking admin status: $e');
      if (!mounted) return;
      setState(() {
        _isAdmin = isOwnerAdmin(user);
      });
    }
  }

  Future<void> _loadBanners() async {
    final bannersSnap =
        await FirebaseFirestore.instance.collection('promo_banners').get();
    if (bannersSnap.docs.isNotEmpty) {
      setState(() {
        _banners = bannersSnap.docs.map((d) => d.data()).toList();
        _bannersLoaded = true;
        _notifyBannersLoadedChanged();
      });
    } else {
      final defaultBanners = [
        {
          'title': 'HOSTEL & PGs',
          'subtitle': 'Find Your Perfect Accommodation',
          'icon': 'home_work',
          'image':
              'https://images.unsplash.com/photo-1522708323590-d24dbb6b0267?auto=format&fit=crop&w=400&q=80',
        },
        {
          'title': 'NEEDY SERVICES',
          'subtitle': 'Get Connected with Local Services',
          'icon': 'support_agent',
          'image':
              'https://images.unsplash.com/photo-1582735689369-4fe89db7114c?auto=format&fit=crop&w=400&q=80',
        },
        {
          'title': 'FLATMATES FINDER',
          'subtitle': 'Connect With Perfect Roommates',
          'icon': 'people',
          'image':
              'https://images.unsplash.com/photo-1522202176988-66273c2fd55f?auto=format&fit=crop&w=400&q=80',
        },
        {
          'title': 'ROOM FINDER',
          'subtitle': 'Discover Your Ideal Space',
          'icon': 'bed',
          'image':
              'https://images.unsplash.com/photo-1586023492125-27b2c045efd7?auto=format&fit=crop&w=400&q=80',
        },
      ];
      for (final banner in defaultBanners) {
        await FirebaseFirestore.instance
            .collection('promo_banners')
            .add(banner);
      }
      setState(() {
        _banners = defaultBanners;
        _bannersLoaded = true;
        _notifyBannersLoadedChanged();
      });
    }
  }

  Future<void> _checkProPlan() async {
    try {
      final currentPlan = await _membershipService.getCurrentPlan();
      final hasAnyActivePlan = await _membershipService.hasActiveMembership();
      final isPrecisionPro =
          currentPlan != null && currentPlan['planId'] == 'plan_precision_pro';

      setState(() {
        _hasPro = isPrecisionPro;
        _hasAnyPremium = hasAnyActivePlan;
        _loadingPro = false;
      });
    } catch (e) {
      debugPrint('Error checking premium plan: $e');
      setState(() {
        _hasPro = false;
        _hasAnyPremium = false;
        _loadingPro = false;
      });
    }
  }

  void _notifyBannersLoadedChanged() {
    widget.onBannersLoadedChanged?.call(_bannersLoaded);
  }

  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    _scrollController.dispose();
    _bannerTimer?.cancel();
    super.dispose();
  }

  void _startBannerRotation() {
    _bannerTimer = Timer.periodic(const Duration(seconds: 4), (timer) {
      if (mounted && _banners.isNotEmpty) {
        setState(() {
          _currentBannerIndex = (_currentBannerIndex + 1) % _banners.length;
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final isWeb = MediaQuery.of(context).size.width > 600;

    if (isWeb) {
      return _buildWebLayout(context);
    } else {
      return _buildMobileLayout(context);
    }
  }

  Widget _buildWebLayout(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Row(
        children: [
          // Left Sidebar Navigation
          Container(
            width: 250,
            color: const Color(0xFF23262F),
            child: Column(
              children: [
                // Header with profile
                Container(
                  padding: const EdgeInsets.all(20),
                  child: Row(
                    children: [
                      GestureDetector(
                        onTap: () => widget.onTabChange?.call(3),
                        child: Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Colors.white.withOpacity(0.4),
                              width: 2,
                            ),
                          ),
                          child: Container(
                            margin: const EdgeInsets.all(2),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.1),
                              shape: BoxShape.circle,
                            ),
                            child: ClipOval(
                              child:
                                  _profileImageUrl != null
                                      ? CachedNetworkImage(
                                        imageUrl: _profileImageUrl!,
                                        width: 44,
                                        height: 44,
                                        fit: BoxFit.cover,
                                        placeholder:
                                            (context, url) => Container(
                                              color: Colors.grey[800],
                                              child: Icon(
                                                Icons.person,
                                                color: BuddyTheme.primaryColor,
                                                size: 24,
                                              ),
                                            ),
                                        errorWidget:
                                            (context, url, error) => Container(
                                              color: Colors.grey[800],
                                              child: Icon(
                                                Icons.person,
                                                color: BuddyTheme.primaryColor,
                                                size: 24,
                                              ),
                                            ),
                                      )
                                      : Container(
                                        color: Colors.grey[800],
                                        child: Icon(
                                          Icons.person,
                                          color: BuddyTheme.primaryColor,
                                          size: 24,
                                        ),
                                      ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Hello $_userName,',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      _buildMessagesButton(true),
                    ],
                  ),
                ),
                const Divider(color: Colors.white24, height: 1),
                // Navigation items
                Expanded(
                  child: Column(
                    children: [
                      _buildWebNavItem(0, Icons.home, 'Home', true),
                      _buildWebNavItem(1, Icons.hotel, 'Need Room', false),
                      _buildWebNavItem(2, Icons.group, 'Need Flatmate', false),
                      _buildWebNavItem(
                        5,
                        Icons.apartment,
                        'Need Hostel/PGs',
                        false,
                      ),
                      _buildWebNavItem(
                        6,
                        Icons.room_service,
                        'Explore Services',
                        false,
                      ),
                      _buildWebNavItem(3, Icons.person, 'Profile', false),
                      _buildWebNavItem(
                        4,
                        Icons.location_on,
                        'Search Nearby',
                        false,
                      ),
                    ],
                  ),
                ),
                // + button at bottom
                Container(
                  padding: const EdgeInsets.all(20),
                  child: Container(
                    decoration: BuddyTheme.fabShadowDecoration,
                    child: FloatingActionButton(
                      heroTag: "web_fab",
                      onPressed: () => _showActionSheet(context),
                      backgroundColor: BuddyTheme.primaryColor,
                      shape: const CircleBorder(),
                      elevation: BuddyTheme.elevationSm,
                      child: const Icon(
                        Icons.add,
                        size: BuddyTheme.iconSizeMd,
                        color: BuddyTheme.textLightColor,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          // Main content area
          Expanded(
            child: Container(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  _buildWebBannerCarousel(context),
                  const SizedBox(height: 24),
                  Expanded(child: _buildWebCardsGrid(context)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWebNavItem(
    int index,
    IconData icon,
    String label,
    bool isSelected,
  ) {
    return InkWell(
      onTap: () {
        if (index == 4) {
          if (!_hasPro) {
            _showProBottomSheet(context);
          } else {
            _handleSearchNearby(context);
          }
        } else if (index == 5) {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => HostelpgPage()),
          );
        } else if (index == 6) {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => ServicesPage()),
          );
        } else {
          widget.onTabChange?.call(index);
        }
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        color:
            isSelected
                ? BuddyTheme.primaryColor.withOpacity(0.1)
                : Colors.transparent,
        child: Row(
          children: [
            Icon(
              icon,
              color: isSelected ? BuddyTheme.primaryColor : Colors.white70,
              size: 24,
            ),
            const SizedBox(width: 12),
            Text(
              label,
              style: TextStyle(
                color: isSelected ? BuddyTheme.primaryColor : Colors.white70,
                fontSize: 16,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _handleSearchNearby(BuildContext context) async {
    HapticFeedback.lightImpact();
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => MapLocationPicker(showRadiusPicker: true),
      ),
    );
    if (result != null &&
        result is Map &&
        result['location'] != null &&
        result['radius'] != null) {
      final picked = result['location'];
      final selectedRadius = result['radius'];
      Navigator.push(
        context,
        MaterialPageRoute(
          builder:
              (context) => FeaturesMapSearchPage(
                center: picked,
                radiusKm: selectedRadius,
              ),
        ),
      );
    }
  }

  Widget _buildWebBannerCarousel(BuildContext context) {
    final theme = Theme.of(context);
    if (!_bannersLoaded) {
      return const Center(child: CircularProgressIndicator());
    }
    return Stack(
      children: [
        _BannerCarouselWidget(banners: _banners, theme: theme),
        if (_isAdmin)
          Positioned(
            top: 0,
            right: 0,
            child: IconButton(
              icon: const Icon(Icons.edit, color: Colors.orange),
              tooltip: 'Edit Banners',
              onPressed: () => _showAdminEditBannersDialog(context),
            ),
          ),
      ],
    );
  }

  Widget _buildWebCardsGrid(BuildContext context) {
    return GridView.count(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisCount: 2,
      crossAxisSpacing: 16,
      mainAxisSpacing: 16,
      childAspectRatio: 2.2,
      children: [
        _buildCategoryCard(
          context: context,
          title: 'Hostels & PGs',
          subtitle: 'Find Your Perfect Accommodation',
          imageUrl:
              'https://images.unsplash.com/photo-1555854877-bab0e564b8d5?auto=format&fit=crop&w=800&q=80',
          icon: Icons.apartment_rounded,
          color: BuddyTheme.primaryColor,
          height: 140,
          onTap:
              () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => HostelpgPage()),
              ),
        ),
        _buildCategoryCard(
          context: context,
          title: 'Services',
          subtitle: 'Discover Nearby Amenities',
          imageUrl:
              'https://images.unsplash.com/photo-1441986300917-64674bd600d8?auto=format&fit=crop&w=800&q=80',
          icon: Icons.room_service_rounded,
          color: BuddyTheme.accentColor,
          height: 140,
          onTap:
              () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => ServicesPage()),
              ),
        ),
        _buildCategoryCard(
          context: context,
          title: 'Rooms',
          subtitle: 'Looking for a Room to Rent?',
          imageUrl:
              'https://images.unsplash.com/photo-1586023492125-27b2c045efd7?auto=format&fit=crop&w=800&q=80',
          icon: Icons.hotel_rounded,
          color: BuddyTheme.successColor,
          height: 140,
          onTap: () => widget.onTabChange?.call(1),
        ),
        _buildCategoryCard(
          context: context,
          title: 'Flatmates',
          subtitle: 'Find Your Perfect Flatmate Match',
          imageUrl:
              'https://images.unsplash.com/photo-1522202176988-66273c2fd55f?auto=format&fit=crop&w=800&q=80',
          icon: Icons.group_rounded,
          color: BuddyTheme.warningColor,
          height: 140,
          onTap: () => widget.onTabChange?.call(2),
        ),
      ],
    );
  }

  /// Reusable category card with rich aesthetics and responsive design
  Widget _buildCategoryCard({
    required BuildContext context,
    required String title,
    required String subtitle,
    required String imageUrl,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
    double? height = 135,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          HapticFeedback.lightImpact();
          onTap();
        },
        borderRadius: BorderRadius.circular(16),
        child: Container(
          height: height,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.white.withOpacity(0.08), width: 1),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.35),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
              BoxShadow(
                color: color.withOpacity(0.12),
                blurRadius: 10,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Stack(
              fit: StackFit.expand,
              children: [
                // Background image
                CachedNetworkImage(
                  imageUrl: imageUrl,
                  fit: BoxFit.cover,
                  placeholder:
                      (context, url) => Shimmer.fromColors(
                        baseColor: const Color(0xFF23262F),
                        highlightColor: const Color(0xFF2C303B),
                        child: Container(color: const Color(0xFF23262F)),
                      ),
                  errorWidget:
                      (context, url, error) => Container(
                        color: const Color(0xFF23262F),
                        child: Icon(icon, color: color, size: 36),
                      ),
                ),
                // Gradient overlay for contrast
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.black.withOpacity(0.12),
                        Colors.black.withOpacity(0.40),
                        Colors.black.withOpacity(0.88),
                      ],
                      stops: const [0.0, 0.45, 1.0],
                    ),
                  ),
                ),
                // Top-right category icon in subtle frosted badge
                Positioned(
                  top: 10,
                  right: 10,
                  child: Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.45),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: Colors.white.withOpacity(0.15),
                        width: 1,
                      ),
                    ),
                    child: Icon(icon, color: Colors.white, size: 14),
                  ),
                ),
                // Bottom title & subtitle
                Positioned(
                  left: 12,
                  right: 12,
                  bottom: 12,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.2,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.85),
                          fontSize: 11,
                          fontWeight: FontWeight.w400,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Compact 2x2 Category Grid for mobile
  /// When [fill] is true the two rows expand to share the available height
  /// (used so the cards fill the screen down to the tab bar).
  Widget _buildCategoryGrid(BuildContext context, {bool fill = false}) {
    final double? cardHeight = fill ? null : 135;
    Widget row(List<Widget> cards) {
      final r = Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: cards[0]),
          const SizedBox(width: 12),
          Expanded(child: cards[1]),
        ],
      );
      return fill ? Expanded(child: r) : IntrinsicHeight(child: r);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 3,
              height: 16,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [BuddyTheme.primaryColor, BuddyTheme.secondaryColor],
                ),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(width: 8),
            const Text(
              'Explore Categories',
              style: TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.bold,
                letterSpacing: 0.3,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        row([
          _buildCategoryCard(
            context: context,
            height: cardHeight,
            title: 'Hostels & PGs',
            subtitle: 'Find Accommodations',
            imageUrl:
                'https://images.unsplash.com/photo-1555854877-bab0e564b8d5?auto=format&fit=crop&w=800&q=80',
            icon: Icons.apartment_rounded,
            color: BuddyTheme.primaryColor,
            onTap:
                () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => HostelpgPage()),
                ),
          ),
          _buildCategoryCard(
            context: context,
            height: cardHeight,
            title: 'Services',
            subtitle: 'Mess, Laundry & More',
            imageUrl:
                'https://images.unsplash.com/photo-1441986300917-64674bd600d8?auto=format&fit=crop&w=800&q=80',
            icon: Icons.room_service_rounded,
            color: BuddyTheme.accentColor,
            onTap:
                () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => ServicesPage()),
                ),
          ),
        ]),
        const SizedBox(height: 12),
        row([
          _buildCategoryCard(
            context: context,
            height: cardHeight,
            title: 'Rooms',
            subtitle: 'Find Rooms to Rent',
            imageUrl:
                'https://images.unsplash.com/photo-1586023492125-27b2c045efd7?auto=format&fit=crop&w=800&q=80',
            icon: Icons.hotel_rounded,
            color: BuddyTheme.successColor,
            onTap: () => widget.onTabChange?.call(1),
          ),
          _buildCategoryCard(
            context: context,
            height: cardHeight,
            title: 'Flatmates',
            subtitle: 'Match With Flatmates',
            imageUrl:
                'https://images.unsplash.com/photo-1522202176988-66273c2fd55f?auto=format&fit=crop&w=800&q=80',
            icon: Icons.group_rounded,
            color: BuddyTheme.warningColor,
            onTap: () => widget.onTabChange?.call(2),
          ),
        ]),
      ],
    );
  }

  Widget _buildSavedSearchesSection(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return StreamBuilder<List<SavedSearch>>(
      stream: SavedSearchService().getSavedSearchesStream(),
      builder: (context, snapshot) {
        if (!snapshot.hasData || snapshot.data!.isEmpty) {
          return const SizedBox.shrink();
        }
        final searches = snapshot.data!;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Row(
                children: [
                  Container(
                    width: 3,
                    height: 16,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [
                          BuddyTheme.primaryColor,
                          BuddyTheme.secondaryColor,
                        ],
                      ),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Text(
                    'Saved Searches & Alerts',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.3,
                    ),
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: BuddyTheme.primaryColor.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '${searches.length}',
                      style: const TextStyle(
                        color: BuddyTheme.primaryColor,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 95,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: searches.length,
                separatorBuilder: (_, __) => const SizedBox(width: 10),
                itemBuilder: (context, index) {
                  final search = searches[index];
                  return Container(
                    width: 220,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF23262F) : Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color:
                            isDark
                                ? const Color(0xFF374151)
                                : const Color(0xFFE5E7EB),
                        width: 1,
                      ),
                    ),
                    child: InkWell(
                      onTap: () {
                        if (search.category == 'flatmate') {
                          widget.onTabChange?.call(2);
                        } else if (search.category == 'hostel') {
                          Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => HostelpgPage()),
                          );
                        } else if (search.category == 'service') {
                          Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => ServicesPage()),
                          );
                        } else {
                          widget.onTabChange?.call(1);
                        }
                      },
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: BuddyTheme.primaryColor.withOpacity(
                                    0.12,
                                  ),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  search.category.toUpperCase(),
                                  style: const TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                    color: BuddyTheme.primaryColor,
                                  ),
                                ),
                              ),
                              const Spacer(),
                              if (search.enableAlerts)
                                const Icon(
                                  Icons.notifications_active,
                                  size: 14,
                                  color: Color(0xFF10B981),
                                ),
                              const SizedBox(width: 4),
                              GestureDetector(
                                onTap:
                                    () => SavedSearchService()
                                        .deleteSavedSearch(search.id),
                                child: Icon(
                                  Icons.close,
                                  size: 14,
                                  color: Colors.white.withOpacity(0.5),
                                ),
                              ),
                            ],
                          ),
                          Text(
                            search.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            search.criteria.formatSummary(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.white.withOpacity(0.6),
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildMobileLayout(BuildContext context) {
    return SafeArea(
      child: RefreshIndicator(
        onRefresh: () async {
          await Future.delayed(const Duration(seconds: 1));
          _loadBanners();
          _loadUserName();
          _loadProfileImage();
          _checkProPlan();
        },
        color: BuddyTheme.primaryColor,
        child: CustomScrollView(
          controller: _scrollController,
          physics: const AlwaysScrollableScrollPhysics(
            parent: RangeMaintainingScrollPhysics(),
          ),
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.only(
                left: BuddyTheme.spacingMd,
                right: BuddyTheme.spacingMd,
                bottom: BuddyTheme.spacingMd,
              ),
              sliver: SliverList(
                delegate: SliverChildListDelegate([
                  _buildUpdatedHeader(context),
                  const SizedBox(height: 14),
                  _buildPremiumLocationSearchCard(context),
                  const SizedBox(height: 18),
                ]),
              ),
            ),
            // Category cards stretch to fill the rest of the screen (down to
            // the tab bar), within sensible min/max sizes.
            SliverPadding(
              padding: const EdgeInsets.symmetric(
                horizontal: BuddyTheme.spacingMd,
              ),
              sliver: SliverLayoutBuilder(
                builder: (context, constraints) {
                  const minCard = 135.0,
                      maxCard = 230.0,
                      chrome = 12.0 + 28.0 + 8.0;
                  final cardH = (((constraints.viewportMainAxisExtent -
                                  constraints.precedingScrollExtent) -
                              chrome -
                              BuddyTheme.spacingMd) /
                          2)
                      .clamp(minCard, maxCard);
                  return SliverToBoxAdapter(
                    child: SizedBox(
                      height: cardH * 2 + chrome,
                      child: _buildCategoryGrid(context, fill: true),
                    ),
                  );
                },
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.only(
                left: BuddyTheme.spacingMd,
                right: BuddyTheme.spacingMd,
                bottom: BuddyTheme.spacingMd,
              ),
              sliver: SliverList(
                delegate: SliverChildListDelegate([
                  const SizedBox(height: 16),
                  _buildSavedSearchesSection(context),
                  const SizedBox(height: 16),
                  // Sponsored native ad for free users
                  AnimatedBuilder(
                    animation: MonetizationResolver(),
                    builder: (context, _) {
                      if (MonetizationResolver().shouldShowAds) {
                        return const Column(
                          children: [
                            SponsoredNativeAdCard(),
                            SizedBox(height: BuddyTheme.spacingMd),
                          ],
                        );
                      }
                      return const SizedBox.shrink();
                    },
                  ),
                ]),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showActionSheet(BuildContext context) async {
    final result = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => const ActionBottomSheet(),
    );

    if (result != null && mounted) {
      widget.onTabChange?.call(result);
    }
  }

  /// Live Precision Pro price from plan_prices/precision_pro (same source and
  /// field order as PremiumPlansPage). Returns the price users pay and, when
  /// discounted, the original price.
  Future<({double? pay, double? original})> _fetchPrecisionProPrice() async {
    try {
      final doc =
          await FirebaseFirestore.instance
              .collection('plan_prices')
              .doc('precision_pro')
              .get();
      final data = doc.data();
      if (data == null) return (pay: null, original: null);
      final actual =
          (data['actual_price'] as num?)?.toDouble() ??
          (data['amount'] as num?)?.toDouble() ??
          (data['price'] as num?)?.toDouble();
      final discounted = (data['discounted_price'] as num?)?.toDouble();
      if (discounted != null &&
          discounted > 0 &&
          (actual == null || discounted < actual)) {
        return (pay: discounted, original: actual);
      }
      return (pay: actual, original: null);
    } catch (e) {
      debugPrint('Error loading Precision Pro price: $e');
      return (pay: null, original: null);
    }
  }

  String _rupees(double v) =>
      '₹${v == v.roundToDouble() ? v.toInt() : v.toStringAsFixed(2)}';

  void _showProBottomSheet(BuildContext context) {
    final priceFuture = _fetchPrecisionProPrice();
    final List<String> proFeatures = [
      'Pin Drop & Radius Search feature for hyper-targeted browsing',
      'Unlimited Chat & Call access for 1 Month',
    ];
    final Color proColor = Colors.orangeAccent;
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder:
          (ctx) => Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFF2A2A2A), Color(0xFF1A1A1A)],
              ),
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: Container(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey[600],
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(height: 24),
                  const Text(
                    'Upgrade to Precision Pro',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Get access to advanced search features',
                    style: TextStyle(color: Colors.grey[400], fontSize: 16),
                  ),
                  const SizedBox(height: 24),
                  ...proFeatures.map(
                    (feature) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Row(
                        children: [
                          Icon(Icons.check_circle, color: proColor, size: 20),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              feature,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 14,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () {
                        Navigator.pop(context);
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => PremiumPlansPage(),
                          ),
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: proColor,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: FutureBuilder<({double? pay, double? original})>(
                        future: priceFuture,
                        builder: (context, snap) {
                          const style = TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          );
                          if (snap.connectionState != ConnectionState.done) {
                            return const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.5,
                                color: Colors.white,
                              ),
                            );
                          }
                          final pay = snap.data?.pay;
                          final original = snap.data?.original;
                          if (pay == null) {
                            return const Text('See Plans', style: style);
                          }
                          return Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'Upgrade Now - ${_rupees(pay)}',
                                style: style,
                              ),
                              if (original != null) ...[
                                const SizedBox(width: 8),
                                Text(
                                  _rupees(original),
                                  style: style.copyWith(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500,
                                    color: Colors.white70,
                                    decoration: TextDecoration.lineThrough,
                                    decorationColor: Colors.white70,
                                  ),
                                ),
                              ],
                            ],
                          );
                        },
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
              ),
            ),
          ),
    );
  }

  // ---------------------------------------------------------------------------
  // iOS-style greeting header
  // ---------------------------------------------------------------------------

  String get _firstName {
    final n = _userName.trim();
    if (n.isEmpty) return '';
    return n.split(RegExp(r'\s+')).first;
  }

  String get _initials {
    final parts = _userName
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty);
    final letters = parts.take(2).map((p) => p[0].toUpperCase()).join();
    return letters.isEmpty ? '' : letters;
  }

  String _greetingForNow() {
    final h = DateTime.now().hour;
    if (h >= 5 && h < 12) return 'Good morning';
    if (h >= 12 && h < 17) return 'Good afternoon';
    if (h >= 17 && h < 22) return 'Good evening';
    return 'Good night';
  }

  Widget _buildGreetingRow(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primaryText = isDark ? Colors.white : const Color(0xFF1C1C1E);

    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _firstName.isEmpty
                      ? _greetingForNow()
                      : '${_greetingForNow()},',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w500,
                    letterSpacing: -0.2,
                    color: primaryText.withValues(alpha: 0.6),
                  ),
                ),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 350),
                  switchInCurve: Curves.easeOutCubic,
                  transitionBuilder:
                      (child, anim) => FadeTransition(
                        opacity: anim,
                        child: SlideTransition(
                          position: Tween<Offset>(
                            begin: const Offset(0, 0.15),
                            end: Offset.zero,
                          ).animate(anim),
                          child: child,
                        ),
                      ),
                  child: Text(
                    _firstName,
                    key: ValueKey(_firstName),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 32,
                      height: 1.15,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -1.0,
                      color: primaryText,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          SizedBox(
            height: 52,
            child: Center(child: _buildMessagesButton(isDark)),
          ),
          const SizedBox(width: 8),
          _buildHeaderAvatar(theme, isDark),
        ],
      ),
    );
  }

  void _openMessages() {
    HapticFeedback.selectionClick();
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const ChatListScreen()),
    );
  }

  Widget _buildMessagesButton(bool isDark) {
    return IconButton(
      tooltip: 'Messages',
      onPressed: _openMessages,
      icon: const Icon(CupertinoIcons.chat_bubble_2_fill, size: 20),
      style: IconButton.styleFrom(
        fixedSize: const Size(44, 44),
        shape: const CircleBorder(),
        foregroundColor: BuddyTheme.primaryColor,
        backgroundColor: BuddyTheme.primaryColor.withValues(
          alpha: isDark ? 0.22 : 0.12,
        ),
      ),
    );
  }

  Widget _buildHeaderAvatar(ThemeData theme, bool isDark) {
    Widget fallback() => Container(
      alignment: Alignment.center,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            BuddyTheme.primaryColor.withValues(alpha: 0.85),
            Color.lerp(BuddyTheme.primaryColor, Colors.black, 0.35)!,
          ],
        ),
      ),
      child:
          _initials.isEmpty
              ? const Icon(Icons.person_rounded, color: Colors.white, size: 24)
              : Text(
                _initials,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.5,
                ),
              ),
    );

    return Semantics(
      button: true,
      label: 'Open profile',
      child: GestureDetector(
        onTap: () {
          HapticFeedback.selectionClick();
          widget.onTabChange?.call(3);
        },
        child: Container(
          width: 52,
          height: 52,
          padding: const EdgeInsets.all(2.5),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                BuddyTheme.primaryColor,
                BuddyTheme.primaryColor.withValues(alpha: 0.35),
              ],
            ),
            boxShadow: [
              BoxShadow(
                color: BuddyTheme.primaryColor.withValues(alpha: 0.25),
                blurRadius: 14,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Container(
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isDark ? Colors.black : Colors.white,
            ),
            child: ClipOval(
              child:
                  (_profileImageUrl != null && _profileImageUrl!.isNotEmpty)
                      ? CachedNetworkImage(
                        imageUrl: _profileImageUrl!,
                        fit: BoxFit.cover,
                        placeholder: (context, url) => fallback(),
                        errorWidget: (context, url, error) => fallback(),
                      )
                      : fallback(),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildUpdatedHeader(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 2.0),
      child: Column(
        children: [
          _buildGreetingRow(context),
          const SizedBox(height: 16),
          // Promotional Banner Carousel
          _buildPromoBannerCarousel(context),
        ],
      ),
    );
  }

  Widget _buildPremiumLocationSearchCard(BuildContext context) {
    final theme = Theme.of(context);
    if (_loadingPro) {
      return const Center(child: CircularProgressIndicator());
    }
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 2.0),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            BuddyTheme.primaryColor.withOpacity(0.9),
            BuddyTheme.primaryColor.withOpacity(0.7),
            BuddyTheme.secondaryColor.withOpacity(0.8),
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: BuddyTheme.primaryColor.withOpacity(0.3),
            blurRadius: 15,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () async {
            if (!_hasPro) {
              _showProBottomSheet(context);
              return;
            }
            _handleSearchNearby(context);
          },
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                // Left side - Icon and badge
                Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.9),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.star, color: Colors.amber[600], size: 10),
                          const SizedBox(width: 2),
                          const Text(
                            'PREMIUM',
                            style: TextStyle(
                              color: BuddyTheme.primaryColor,
                              fontWeight: FontWeight.bold,
                              fontSize: 8,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    TweenAnimationBuilder(
                      tween: Tween<double>(begin: 0, end: 1),
                      duration: const Duration(milliseconds: 1500),
                      builder: (context, double value, child) {
                        return Transform.scale(
                          scale: 0.8 + (0.2 * value),
                          child: Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.2),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Colors.white.withOpacity(0.3),
                                width: 1.5,
                              ),
                            ),
                            child: const Icon(
                              Icons.location_on,
                              color: Colors.white,
                              size: 18,
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                ),
                const SizedBox(width: 12),
                // Center - Content
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        'Search Nearby',
                        style: theme.textTheme.titleLarge?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Find accommodations & services around your location',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: Colors.white.withOpacity(0.9),
                          fontSize: 11,
                          height: 1.2,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                // Right side - Action button
                InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: () async {
                    if (!_hasPro) {
                      _showProBottomSheet(context);
                      return;
                    }
                    _handleSearchNearby(context);
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: Colors.white.withOpacity(0.3)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.pin_drop,
                          color: Colors.white,
                          size: 12,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'Pin',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPromoBannerCarousel(BuildContext context) {
    final theme = Theme.of(context);
    if (!_bannersLoaded) {
      return const Center(child: CircularProgressIndicator());
    }
    return Stack(
      children: [
        _BannerCarouselWidget(banners: _banners, theme: theme),
        if (_isAdmin)
          Positioned(
            top: 0,
            right: 0,
            child: IconButton(
              icon: const Icon(Icons.edit, color: Colors.orange),
              tooltip: 'Edit Banners',
              onPressed: () => _showAdminEditBannersDialog(context),
            ),
          ),
      ],
    );
  }

  void _showAdminEditBannersDialog(BuildContext context) async {
    await showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setState) {
            return SimpleDialog(
              title: const Text('Edit Promo Banners'),
              children: [
                ...List.generate(_banners.length, (i) {
                  final b = _banners[i];
                  return ListTile(
                    leading:
                        b['image'] != null
                            ? Image.network(
                              b['image'],
                              width: 40,
                              height: 40,
                              fit: BoxFit.cover,
                            )
                            : null,
                    title: Text(b['title'] ?? ''),
                    subtitle: Text(b['subtitle'] ?? ''),
                    trailing: const Icon(Icons.edit),
                    onTap: () {
                      Navigator.pop(context);
                      _editBanner(i);
                    },
                  );
                }),
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.add, color: Colors.green),
                  title: const Text('Add New Banner'),
                  onTap: () async {
                    Navigator.pop(context);
                    await _addNewBanner(context);
                  },
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _editBanner(int index) async {
    final banner = _banners[index];
    final titleController = TextEditingController(text: banner['title']);
    final subtitleController = TextEditingController(text: banner['subtitle']);
    String iconName = banner['icon'] ?? 'home_work';
    String imageUrl = banner['image'] ?? '';
    File? newImageFile;
    await showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Edit Banner'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: titleController,
                  decoration: const InputDecoration(labelText: 'Title'),
                ),
                TextField(
                  controller: subtitleController,
                  decoration: const InputDecoration(labelText: 'Subtitle'),
                ),
                DropdownButton<String>(
                  value: iconName,
                  items:
                      [
                            'home_work',
                            'support_agent',
                            'people',
                            'bed',
                            'room_service',
                            'group',
                            'hotel',
                          ]
                          .map(
                            (icon) => DropdownMenuItem(
                              value: icon,
                              child: Text(icon),
                            ),
                          )
                          .toList(),
                  onChanged: (v) {
                    if (v != null) setState(() => iconName = v);
                  },
                ),
                const SizedBox(height: 8),
                imageUrl.isNotEmpty
                    ? Image.network(imageUrl, height: 80)
                    : const SizedBox.shrink(),
                ElevatedButton.icon(
                  icon: const Icon(Icons.upload),
                  label: const Text('Change Image'),
                  onPressed: () async {
                    final picked = await ImagePicker().pickImage(
                      source: ImageSource.gallery,
                    );
                    if (picked != null) {
                      newImageFile = File(picked.path);
                    }
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                String newImageUrl = imageUrl;
                if (newImageFile != null) {
                  newImageUrl = await FirebaseStorageService.uploadImage(
                    newImageFile!.path,
                  );
                }
                final bannersSnap =
                    await FirebaseFirestore.instance
                        .collection('promo_banners')
                        .get();
                final docId = bannersSnap.docs[index].id;
                await FirebaseFirestore.instance
                    .collection('promo_banners')
                    .doc(docId)
                    .update({
                      'title': titleController.text,
                      'subtitle': subtitleController.text,
                      'icon': iconName,
                      'image': newImageUrl,
                    });
                Navigator.pop(context);
                _loadBanners();
              },
              child: const Text('Save'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _addNewBanner(BuildContext context) async {
    final titleController = TextEditingController();
    final subtitleController = TextEditingController();
    String iconName = 'home_work';
    File? newImageFile;
    String? imageUrl;
    await showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Add New Banner'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: titleController,
                  decoration: const InputDecoration(labelText: 'Title'),
                ),
                TextField(
                  controller: subtitleController,
                  decoration: const InputDecoration(labelText: 'Subtitle'),
                ),
                DropdownButton<String>(
                  value: iconName,
                  items:
                      [
                            'home_work',
                            'support_agent',
                            'people',
                            'bed',
                            'room_service',
                            'group',
                            'hotel',
                          ]
                          .map(
                            (icon) => DropdownMenuItem(
                              value: icon,
                              child: Text(icon),
                            ),
                          )
                          .toList(),
                  onChanged: (v) {
                    if (v != null) {
                      iconName = v;
                      (context as Element).markNeedsBuild();
                    }
                  },
                ),
                const SizedBox(height: 8),
                imageUrl != null
                    ? Image.network(imageUrl!, height: 80)
                    : const SizedBox.shrink(),
                ElevatedButton.icon(
                  icon: const Icon(Icons.upload),
                  label: const Text('Select Image'),
                  onPressed: () async {
                    final picked = await ImagePicker().pickImage(
                      source: ImageSource.gallery,
                    );
                    if (picked != null) {
                      newImageFile = File(picked.path);
                      imageUrl = await FirebaseStorageService.uploadImage(
                        newImageFile!.path,
                      );
                      (context as Element).markNeedsBuild();
                    }
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                if (titleController.text.isEmpty ||
                    subtitleController.text.isEmpty ||
                    imageUrl == null) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Please fill all fields and select an image.',
                      ),
                    ),
                  );
                  return;
                }
                await FirebaseFirestore.instance
                    .collection('promo_banners')
                    .add({
                      'title': titleController.text,
                      'subtitle': subtitleController.text,
                      'icon': iconName,
                      'image': imageUrl,
                    });
                Navigator.pop(context);
                _loadBanners();
              },
              child: const Text('Add'),
            ),
          ],
        );
      },
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _selectedIndex = 0;
  bool _bannersLoaded = false;

  void _onItemTapped(int index) {
    setState(() {
      _selectedIndex = index;
    });
  }

  void _onBannersLoadedChanged(bool loaded) {
    if (_bannersLoaded != loaded) {
      setState(() {
        _bannersLoaded = loaded;
      });
    }
  }

  late List<Widget> _pages;

  @override
  void initState() {
    super.initState();
    _pages = [
      HomePage(
        key: const Key('home'),
        onTabChange: _onItemTapped,
        onBannersLoadedChanged: _onBannersLoadedChanged,
      ),
      NeedRoomPage(key: const Key('needroom')),
      NeedFlatmatePage(key: const Key('needflatmate')),
      ProfilePage(key: const Key('profile')),
    ];
  }

  void _showActionSheet(BuildContext context) async {
    final result = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => const ActionBottomSheet(),
    );

    if (result != null && mounted) {
      setState(() => _selectedIndex = result);
    }
  }

  Future<bool> _onWillPop() async {
    if (_selectedIndex != 0) {
      setState(() {
        _selectedIndex = 0;
      });
      return false;
    }
    SystemNavigator.pop();
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final darkTheme = ThemeData.dark();
    final isWeb = MediaQuery.of(context).size.width > 600;

    return Theme(
      data: darkTheme,
      child: WillPopScope(
        onWillPop: _onWillPop,
        child: Scaffold(
          backgroundColor: Colors.black,
          // Let pages scroll behind the floating, translucent tab bar.
          extendBody: !isWeb,
          body: AnimatedSwitcher(
            duration: const Duration(milliseconds: 300),
            transitionBuilder:
                (child, animation) =>
                    FadeTransition(opacity: animation, child: child),
            child: _pages[_selectedIndex],
          ),
          bottomNavigationBar:
              _bannersLoaded && !isWeb
                  ? IosTabBar(
                    currentIndex: _selectedIndex,
                    onTap: _onItemTapped,
                    onCenterAction:
                        _selectedIndex == 0
                            ? () => _showActionSheet(context)
                            : null,
                    items: const [
                      IosTabItem(
                        icon: CupertinoIcons.house,
                        activeIcon: CupertinoIcons.house_fill,
                        label: 'Home',
                      ),
                      IosTabItem(
                        icon: Icons.meeting_room_outlined,
                        activeIcon: Icons.meeting_room_rounded,
                        label: 'Rooms',
                      ),
                      IosTabItem(
                        icon: CupertinoIcons.person_2,
                        activeIcon: CupertinoIcons.person_2_fill,
                        label: 'Flatmates',
                      ),
                      IosTabItem(
                        icon: CupertinoIcons.person_crop_circle,
                        activeIcon: CupertinoIcons.person_crop_circle_fill,
                        label: 'Profile',
                      ),
                    ],
                  )
                  : null,
        ),
      ),
    );
  }
}

class _BannerCarouselWidget extends StatefulWidget {
  final List<Map<String, dynamic>> banners;
  final ThemeData theme;

  const _BannerCarouselWidget({required this.banners, required this.theme});

  @override
  State<_BannerCarouselWidget> createState() => _BannerCarouselWidgetState();
}

class _BannerCarouselWidgetState extends State<_BannerCarouselWidget> {
  final PageController _pageController = PageController();
  int _currentIndex = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _startAutoScroll();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  void _startAutoScroll() {
    _timer = Timer.periodic(const Duration(seconds: 4), (timer) {
      if (mounted && _pageController.hasClients && widget.banners.length > 1) {
        try {
          if (_pageController.page != null) {
            _pageController.nextPage(
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeInOut,
            );
          }
        } catch (e) {
          debugPrint('Auto-scroll error: $e');
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (widget.banners.isEmpty) {
      return const SizedBox.shrink();
    }
    return Column(
      children: [
        Container(
          height: 110,
          margin: const EdgeInsets.symmetric(horizontal: 1),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.12),
                blurRadius: 8,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: PageView.builder(
            controller: _pageController,
            onPageChanged: (index) {
              setState(() {
                _currentIndex = index % widget.banners.length;
              });
            },
            itemCount: null, // Infinite loop
            itemBuilder: (context, index) {
              final banner = widget.banners[index % widget.banners.length];
              IconData? iconData;
              switch (banner['icon']) {
                case 'home_work':
                  iconData = Icons.home_work;
                  break;
                case 'support_agent':
                  iconData = Icons.support_agent;
                  break;
                case 'people':
                  iconData = Icons.people;
                  break;
                case 'bed':
                  iconData = Icons.bed;
                  break;
                case 'room_service':
                  iconData = Icons.room_service;
                  break;
                case 'group':
                  iconData = Icons.group;
                  break;
                case 'hotel':
                  iconData = Icons.hotel;
                  break;
                default:
                  iconData = Icons.home_work;
              }
              return Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  color: Theme.of(context).cardColor,
                ),
                child: Stack(
                  children: [
                    // Background image
                    ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child:
                          banner['image'] != null
                              ? CachedNetworkImage(
                                imageUrl: banner['image'],
                                height: 110,
                                width: double.infinity,
                                fit: BoxFit.cover,
                                placeholder:
                                    (context, url) => Shimmer.fromColors(
                                      baseColor:
                                          widget
                                              .theme
                                              .colorScheme
                                              .surfaceContainerHighest,
                                      highlightColor:
                                          widget.theme.colorScheme.surface,
                                      child: Container(
                                        height: 110,
                                        color:
                                            widget
                                                .theme
                                                .colorScheme
                                                .surfaceContainerHighest,
                                      ),
                                    ),
                                errorWidget:
                                    (context, url, error) => Container(
                                      height: 110,
                                      color: widget.theme.colorScheme.surface,
                                      child: Icon(
                                        iconData,
                                        size: 36,
                                        color: widget.theme.colorScheme.primary,
                                      ),
                                    ),
                              )
                              : Container(
                                height: 110,
                                color: widget.theme.colorScheme.surface,
                                child: Icon(
                                  iconData,
                                  size: 36,
                                  color: widget.theme.colorScheme.primary,
                                ),
                              ),
                    ),
                    // Dark overlay for crisp text readability
                    Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        gradient: LinearGradient(
                          begin: Alignment.centerLeft,
                          end: Alignment.centerRight,
                          colors: [
                            Colors.black.withOpacity(0.7),
                            Colors.black.withOpacity(0.4),
                          ],
                        ),
                      ),
                    ),
                    // Content
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 14,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  banner['title'] as String,
                                  style: widget.theme.textTheme.titleLarge
                                      ?.copyWith(
                                        color: Colors.white,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 16,
                                      ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  banner['subtitle'] as String,
                                  style: widget.theme.textTheme.bodyMedium
                                      ?.copyWith(
                                        color: Colors.white.withOpacity(0.9),
                                        fontSize: 12,
                                      ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.15),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              iconData,
                              color: Colors.white,
                              size: 24,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 6),
        // Page indicators
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(
            widget.banners.length,
            (index) => AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              margin: const EdgeInsets.symmetric(horizontal: 2),
              height: 4,
              width: _currentIndex == index ? 16 : 4,
              decoration: BoxDecoration(
                color:
                    _currentIndex == index
                        ? BuddyTheme.primaryColor
                        : BuddyTheme.primaryColor.withOpacity(0.3),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
