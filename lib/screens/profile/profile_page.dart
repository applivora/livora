import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:shimmer/shimmer.dart';
import 'package:buddy/config/theme.dart';
import 'package:buddy/config/admin_config.dart';
import 'package:buddy/widgets/ios_tab_bar.dart';
import 'package:buddy/screens/admin/moderation_screen.dart';
import 'package:buddy/screens/admin/change_price_page.dart';
import 'package:buddy/screens/profile/edit_profile.dart';
import 'package:buddy/screens/profile/wishlist_page.dart';
import 'package:buddy/screens/settings/settings_page.dart';
import 'package:buddy/screens/listings/banner_changing.dart';
import 'package:buddy/screens/chat/chat_list_screen.dart';

import 'package:buddy/screens/payment/premium_plans_page.dart';
import 'package:buddy/services/user_repository.dart';
import 'package:buddy/services/optimized_image_service.dart';
import 'package:buddy/services/performance_monitor_service.dart';
import 'package:buddy/services/membership_service.dart';
import 'package:buddy/widgets/common/verification_badge.dart';
import 'package:buddy/screens/profile/verification_sheet.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  final OptimizedImageService _imageService = OptimizedImageService();
  final PerformanceMonitorService _performanceMonitor =
      PerformanceMonitorService();
  final MembershipService _membershipService = MembershipService();
  User? _user;
  bool _isLoggingOut = false;
  String _profileImageUrlFromFirestore = '';
  String? _firestoreEmail;
  bool _hasActiveMembership = false;
  Map<String, dynamic>? _currentPlan;
  StreamSubscription<DocumentSnapshot>? _userDocSubscription;
  StreamSubscription<User?>? _authSubscription;
  StreamSubscription<bool>? _membershipSubscription;

  @override
  void initState() {
    super.initState();
    _listenToUserChanges();
    _listenToFirestoreUserDoc();
    _loadProfileImageUrl();
    _setupMembershipListener();
    _loadMembershipStatus();
  }

  void _listenToUserChanges() {
    _authSubscription = FirebaseAuth.instance.userChanges().listen((user) {
      if (mounted) {
        setState(() {
          _user = user;
        });
      }
    });
  }

  void _setupMembershipListener() {
    _membershipSubscription = _membershipService.membershipStatusStream.listen((
      hasMembership,
    ) {
      if (mounted) {
        setState(() {
          _hasActiveMembership = hasMembership;
        });
      }
    });
  }

  Future<void> _loadMembershipStatus() async {
    try {
      final hasMembership = await _membershipService.hasActiveMembership();
      final currentPlan = await _membershipService.getCurrentPlan();

      if (mounted) {
        setState(() {
          _hasActiveMembership = hasMembership;
          _currentPlan = currentPlan;
        });
      }
    } catch (e) {
      debugPrint('Error loading membership status: $e');
    }
  }

  void _listenToFirestoreUserDoc() {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    _userDocSubscription = FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .snapshots()
        .listen((doc) async {
          if (doc.exists) {
            final data = doc.data();
            String? firestoreEmail = data?['email'];
            String? firestoreUsername = data?['username'];
            setState(() {
              _profileImageUrlFromFirestore = data?['profileImageUrl'] ?? '';
              _firestoreEmail = firestoreEmail;
            });
            // Update displayName if changed in Firestore
            if (firestoreUsername != null &&
                firestoreUsername != _user?.displayName) {
              try {
                await _user?.updateDisplayName(firestoreUsername);
                await _user?.reload();
                setState(() {
                  _user = FirebaseAuth.instance.currentUser;
                });
              } catch (e) {
                // Handle error if needed
              }
            }
            // Update email if changed in Firestore
            if (firestoreEmail != null && firestoreEmail != _user?.email) {
              try {
                await _user?.verifyBeforeUpdateEmail(firestoreEmail);
                await _user?.reload();
                setState(() {
                  _user = FirebaseAuth.instance.currentUser;
                });
              } on FirebaseAuthException catch (e) {
                if (e.code == 'requires-recent-login') {
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Please re-authenticate to update your email.',
                        ),
                        duration: Duration(seconds: 4),
                      ),
                    );
                  }
                } else {
                  // Handle other errors if needed
                }
              } catch (e) {
                // Handle other errors if needed
              }
            }
          }
        });
  }

  @override
  void dispose() {
    _userDocSubscription?.cancel();
    _authSubscription?.cancel();
    _membershipSubscription?.cancel();
    super.dispose();
  }

  Future<void> _loadProfileImageUrl() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    final doc =
        await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .get();
    if (doc.exists && mounted) {
      final data = doc.data();
      setState(() {
        _profileImageUrlFromFirestore = data?['profileImageUrl'] ?? '';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return WillPopScope(
      onWillPop: () async {
        Navigator.of(
          context,
        ).pushNamedAndRemoveUntil('/home', (route) => false);
        return false;
      },
      child: Scaffold(
        backgroundColor:
            isDark ? Colors.black : BuddyTheme.backgroundPrimaryColor,
        body: Stack(
          children: [
            CustomScrollView(
              physics: const BouncingScrollPhysics(),
              slivers: [
                SliverAppBar(
                  expandedHeight: 320,
                  floating: false,
                  pinned: true,
                  backgroundColor:
                      isDark ? Colors.black : BuddyTheme.backgroundPrimaryColor,
                  flexibleSpace: LayoutBuilder(
                    builder: (
                      BuildContext context,
                      BoxConstraints constraints,
                    ) {
                      return FlexibleSpaceBar(
                        collapseMode: CollapseMode.parallax,
                        background: Container(
                          color:
                              isDark
                                  ? Colors.black
                                  : BuddyTheme.backgroundPrimaryColor,
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const SizedBox(height: 60),
                              _buildProfileAvatar(isDark),
                              const SizedBox(height: 20),
                              _buildUserNameSection(isDark),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
                SliverToBoxAdapter(child: _buildAccountSettingsSection(isDark)),
                // Space so Logout scrolls clear of the floating tab bar.
                SliverToBoxAdapter(
                  child: SizedBox(height: IosTabBar.scrollBottomInset(context)),
                ),
              ],
            ),
            if (_isLoggingOut)
              Container(
                color: Colors.black.withOpacity(0.3),
                child: const Center(child: CircularProgressIndicator()),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildProfileAvatar(bool isDark) {
    return Hero(
      tag: 'profile_avatar',
      child: Container(
        width: 120,
        height: 120,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(
            colors:
                isDark
                    ? [
                      Colors.white.withOpacity(0.3),
                      Colors.white.withOpacity(0.1),
                    ]
                    : [
                      BuddyTheme.primaryColor.withOpacity(0.8),
                      BuddyTheme.secondaryColor.withOpacity(0.6),
                    ],
          ),
          boxShadow: [
            BoxShadow(
              color:
                  isDark
                      ? Colors.black.withOpacity(0.2)
                      : BuddyTheme.primaryColor.withOpacity(0.3),
              blurRadius: 20,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        padding: const EdgeInsets.all(4),
        child: Container(
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.white,
          ),
          child: ClipOval(
            child: CachedNetworkImage(
              imageUrl:
                  _profileImageUrlFromFirestore.isNotEmpty
                      ? _profileImageUrlFromFirestore
                      : (_user?.photoURL ?? 'https://via.placeholder.com/150'),
              fit: BoxFit.cover,
              placeholder:
                  (context, url) => Shimmer.fromColors(
                    baseColor: Colors.grey[300]!,
                    highlightColor: Colors.grey[100]!,
                    child: Container(color: Colors.white),
                  ),
              errorWidget:
                  (context, url, error) => Container(
                    color: Colors.grey[100],
                    child: Icon(
                      Icons.person,
                      size: 60,
                      color: Colors.grey[400],
                    ),
                  ),
            ),
          ),
        ),
      ),
    );
  }

  void _openVerificationSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const VerificationSheet(),
    );
  }

  Widget _buildUserNameSection(bool isDark) {
    final isPhoneUser =
        _user?.providerData.any((p) => p.providerId == 'phone') == true;
    final name =
        _user?.displayName?.isNotEmpty == true
            ? _user!.displayName!
            : (_firestoreEmail != null && _firestoreEmail!.trim().isNotEmpty)
            ? _firestoreEmail!.split('@')[0].toUpperCase()
            : (_user?.phoneNumber ?? 'Guest User');
    return Column(
      children: [
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          children: [
            Text(
              name,
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.bold,
                color: isDark ? Colors.white : Colors.black,
                letterSpacing: 0.5,
              ),
            ),
            VerificationBadge(
              userId: _user?.uid,
              size: 20,
              showLabel: true,
              onTap: _openVerificationSheet,
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildAccountSettingsSection(bool isDark) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: BuddyTheme.spacingMd),
      decoration: BuddyTheme.cardDecoration.copyWith(
        color:
            isDark
                ? Colors.grey[900]
                : const Color.fromARGB(255, 240, 238, 238),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.all(BuddyTheme.spacingMd),
            child: Text(
              'Account Settings',
              style: TextStyle(
                fontSize: BuddyTheme.fontSizeLg,
                fontWeight: FontWeight.bold,
                color: isDark ? Colors.white : Colors.black,
              ),
            ),
          ),
          _buildMenuOption(
            icon: Icons.verified_user_outlined,
            iconColor: const Color(0xFF10B981),
            title: 'Verification Center',
            onTap: _openVerificationSheet,
            isDark: isDark,
          ),
          _buildMenuOption(
            icon: Icons.person_outline,
            iconColor: BuddyTheme.primaryColor,
            title: 'Edit Profile',
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const EditProfilePage(),
                ),
              );
            },
            isDark: isDark,
          ),
          // Admin doesn't need plans or a membership status.
          if (!isOwnerAdmin(FirebaseAuth.instance.currentUser)) ...[
            _buildMenuOption(
              icon: Icons.workspace_premium,
              iconColor: Colors.amber,
              title: 'Premium Plans',
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const PremiumPlansPage(),
                  ),
                );
              },
              isDark: isDark,
            ),
            // Membership Status Indicator
            Container(
              margin: const EdgeInsets.symmetric(
                horizontal: BuddyTheme.spacingMd,
              ),
              padding: const EdgeInsets.all(BuddyTheme.spacingMd),
              decoration: BoxDecoration(
                color:
                    _hasActiveMembership
                        ? Colors.green.withOpacity(0.1)
                        : Colors.orange.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color:
                      _hasActiveMembership
                          ? Colors.green.withOpacity(0.3)
                          : Colors.orange.withOpacity(0.3),
                  width: 1,
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    _hasActiveMembership
                        ? Icons.check_circle
                        : Icons.info_outline,
                    color: _hasActiveMembership ? Colors.green : Colors.orange,
                    size: 24,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _hasActiveMembership
                              ? 'Active Membership'
                              : 'No Active Membership',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: isDark ? Colors.white : Colors.black,
                          ),
                        ),
                        if (_currentPlan != null) ...[
                          const SizedBox(height: 4),
                          Text(
                            '${_currentPlan!['name']} - ${_currentPlan!['daysRemaining']} days remaining',
                            style: TextStyle(
                              fontSize: 12,
                              color:
                                  isDark ? Colors.grey[300] : Colors.grey[600],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (_hasActiveMembership)
                    Icon(Icons.verified, color: Colors.green, size: 20),
                ],
              ),
            ),
          ],
          FutureBuilder<List<bool>>(
            future: Future.wait([
              UserRepository.hasActiveListing(),
              UserRepository.hasActivePlan(),
            ]),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return SizedBox(); // Or a loading indicator if you prefer
              }
              if (snapshot.hasData &&
                  (snapshot.data![0] == true || snapshot.data![1] == true)) {
                return _buildMenuOption(
                  icon: Icons.person_outline,
                  iconColor: BuddyTheme.primaryColor,
                  title: 'Messages',
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const ChatListScreen(),
                      ),
                    );
                  },
                  isDark: isDark,
                );
              }
              return SizedBox();
            },
          ),
          // --- Admin: moderation dashboard (reports, hide listings) ---
          if (isOwnerAdmin(FirebaseAuth.instance.currentUser))
            _buildMenuOption(
              icon: Icons.admin_panel_settings,
              iconColor: Colors.redAccent,
              title: 'Moderation Dashboard',
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const ModerationScreen(),
                  ),
                );
              },
              isDark: isDark,
            ),
          // --- Add Change Price button here for admin ---
          if (isOwnerAdmin(FirebaseAuth.instance.currentUser))
            _buildMenuOption(
              icon: Icons.price_change,
              iconColor: Colors.green,
              title: 'Change Price',
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const ChangePricePage(),
                  ),
                );
              },
              isDark: isDark,
            ),
          // --- End Change Price button ---
          // --- Add Change Banner button here for admin ---
          if (isOwnerAdmin(FirebaseAuth.instance.currentUser))
            _buildMenuOption(
              icon: Icons.photo_library,
              iconColor: Colors.deepPurple,
              title: 'Change Promo Banners',
              onTap: () {
                showBannerChangingDialog(context);
              },
              isDark: isDark,
            ),

          // --- End Change Banner button ---
          _buildMenuOption(
            icon: Icons.favorite_border,
            iconColor: BuddyTheme.secondaryColor,
            title: 'Wishlist',
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => WishlistPage()),
              );
            },
            isDark: isDark,
          ),
          _buildMenuOption(
            icon: Icons.security_outlined,
            iconColor: BuddyTheme.successColor,
            title: 'Privacy & Security',
            onTap: () {
              Navigator.pushNamed(context, '/privacyPolicy');
            },
            isDark: isDark,
          ),
          _buildMenuOption(
            icon: Icons.favorite_outline,
            iconColor: Colors.amber,
            title: 'My Listings',
            onTap: () {
              Navigator.pushNamed(context, '/myListings');
            },
            isDark: isDark,
          ),
          _buildMenuOption(
            icon: Icons.settings_outlined,
            iconColor: BuddyTheme.textSecondaryColor,
            title: 'Settings',
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => SettingsPage()),
              );
            },
            isLast: true,
            isDark: isDark,
          ),
          Container(
            margin: const EdgeInsets.all(BuddyTheme.spacingMd),
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () {
                _showLogoutDialog();
              },
              icon: const Icon(Icons.logout, size: BuddyTheme.iconSizeMd),
              label: const Text('Logout'),
              style: ElevatedButton.styleFrom(
                backgroundColor: BuddyTheme.primaryColor,
                foregroundColor: Colors.white,
                minimumSize: const Size.fromHeight(48), // Rectangle, full width
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(6), // Rectangle
                ),
                elevation: 0,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMenuOption({
    required IconData icon,
    required Color iconColor,
    required String title,
    required VoidCallback onTap,
    bool isLast = false,
    required bool isDark,
  }) {
    return Column(
      children: [
        ListTile(
          leading: Container(
            padding: const EdgeInsets.all(BuddyTheme.spacingXs),
            decoration: BoxDecoration(
              color: iconColor.withOpacity(0.1),
              borderRadius: BorderRadius.circular(BuddyTheme.borderRadiusSm),
            ),
            child: Icon(icon, color: iconColor, size: BuddyTheme.iconSizeMd),
          ),
          title: Text(
            title,
            style: TextStyle(
              fontSize: BuddyTheme.fontSizeMd,
              fontWeight: FontWeight.w500,
              color: isDark ? Colors.white : BuddyTheme.textPrimaryColor,
            ),
          ),
          trailing: Icon(
            Icons.chevron_right,
            color: isDark ? Colors.white54 : BuddyTheme.textSecondaryColor,
          ),
          onTap: onTap,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: BuddyTheme.spacingMd,
            vertical: BuddyTheme.spacingXs,
          ),
        ),
        if (!isLast)
          Divider(
            height: 1,
            indent:
                BuddyTheme.spacingMd +
                BuddyTheme.iconSizeMd +
                BuddyTheme.spacingXs,
            endIndent: BuddyTheme.spacingMd,
            color: isDark ? Colors.white24 : BuddyTheme.dividerColor,
          ),
      ],
    );
  }

  void _showLogoutDialog() {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Logout'),
          content: const Text('Are you sure you want to logout?'),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(BuddyTheme.borderRadiusMd),
          ),
          actions: [
            OutlinedButton(
              onPressed: () {
                Navigator.of(context).pop();
              },
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(80, 40),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(
                    BuddyTheme.borderRadiusMd,
                  ),
                ),
                side: BorderSide(color: BuddyTheme.primaryColor),
              ),
              child: const Text(
                'Cancel',
                style: TextStyle(color: BuddyTheme.primaryColor),
              ),
            ),
            ElevatedButton(
              onPressed: () async {
                Navigator.of(context).pop(); // Close dialog
                setState(() {
                  _isLoggingOut = true;
                });

                // Clear all caches before logout
                // Cache clearing handled by OptimizedDataService

                await FirebaseAuth.instance.signOut();
                setState(() {
                  _isLoggingOut = false;
                });
                Navigator.pushNamedAndRemoveUntil(
                  context,
                  '/auth-options',
                  (route) => false,
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: BuddyTheme.primaryColor,
                foregroundColor: Colors.white,
                minimumSize: const Size(80, 40),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(
                    BuddyTheme.borderRadiusMd,
                  ),
                ),
                elevation: 0,
              ),
              child: const Text('Logout'),
            ),
          ],
        );
      },
    );
  }
}
