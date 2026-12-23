import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:buddy/config/admin_config.dart';
import 'package:buddy/config/category_style.dart';
import 'package:buddy/config/livora_tokens.dart';
import 'package:buddy/models/filter_criteria.dart';
import 'package:buddy/models/onboarding_draft.dart';
import 'package:buddy/screens/chat/chat_list_screen.dart';
import 'package:buddy/screens/home/home_nav.dart';
import 'package:buddy/screens/home/pin_search.dart';
import 'package:buddy/screens/home/preferences_screen.dart';
import 'package:buddy/screens/home/sections/next_step_card.dart';
import 'package:buddy/screens/home/sections/people_section.dart';
import 'package:buddy/screens/home/sections/home_header.dart';
import 'package:buddy/screens/home/sections/recent_section.dart';
import 'package:buddy/screens/home/sections/saved_searches_section.dart';
import 'package:buddy/screens/profile/profile_page.dart';
import 'package:buddy/services/monetization_resolver.dart';
import 'package:buddy/services/user_doc.dart';
import 'package:buddy/widgets/ios_tab_bar.dart';
import 'package:buddy/widgets/listing/listing_browser.dart';
import 'package:buddy/widgets/brand_banners.dart';
import 'package:buddy/widgets/listing/nearby_listings.dart';
import 'package:buddy/widgets/livora/lv_search_field.dart';
import 'package:buddy/widgets/livora/lv_section.dart';
import 'package:buddy/widgets/sponsored_native_ad_card.dart';

export 'package:buddy/screens/home/home_screen.dart';

/// Home tab: what fits this person first, categories after.
class HomePage extends StatefulWidget {
  final HomeNav nav;

  const HomePage({super.key, required this.nav});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  StreamSubscription<Map<String, dynamic>?>? _userSub;
  Map<String, dynamic>? _user;
  bool _userLoaded = false;
  int _refreshes = 0;

  @override
  void initState() {
    super.initState();
    _userSub = watchUserDoc().listen(
      (data) {
        if (!mounted) return;
        if (!_userLoaded) _markOwnerAsAdmin(data);
        setState(() {
          _user = data;
          _userLoaded = true;
        });
      },
      onError: (Object e) {
        debugPrint('Could not read profile: $e');
        if (mounted) setState(() => _userLoaded = true);
      },
    );
  }

  @override
  void dispose() {
    _userSub?.cancel();
    super.dispose();
  }

  /// Cloud Functions check accountStatus, so the owner account must carry it.
  Future<void> _markOwnerAsAdmin(Map<String, dynamic>? data) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || data == null || !isOwnerAdmin(user)) return;
    if (data['accountStatus'] == 'admin') return;
    try {
      await FirebaseFirestore.instance.collection('users').doc(user.uid).update(
        {'accountStatus': 'admin'},
      );
    } catch (e) {
      debugPrint('Could not mark owner as admin: $e');
    }
  }

  Future<void> _refresh() async {
    await clearListingCache();
    if (mounted) setState(() => _refreshes++); // Rebuilds the feeds below
  }

  void _open(Widget screen) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => screen));

  @override
  Widget build(BuildContext context) {
    final nav = widget.nav;
    final prefs = OnboardingDraft.fromPrefs(_user?['prefs']);
    final place = prefs.areaLabel.split(',').first.trim();
    final near = place.isEmpty ? '' : ' near $place';
    final account = FirebaseAuth.instance.currentUser;
    void editPlace() => _open(PreferencesScreen(prefs: prefs));
    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        onRefresh: _refresh,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 900),
            child: ListView(
              padding: EdgeInsets.fromLTRB(
                LivoraTokens.space16,
                LivoraTokens.space12,
                LivoraTokens.space16,
                IosTabBar.scrollBottomInset(context),
              ),
              children: [
                HomeHeader(
                  name:
                      '${_user?['username'] ?? _user?['name'] ?? account?.displayName ?? ''}'
                          .trim(),
                  photo:
                      '${_user?['profileImageUrl'] ?? account?.photoURL ?? ''}',
                  place: place,
                  onPlace: editPlace,
                  onMessages: () => _open(const ChatListScreen()),
                  onProfile: () => _open(const ProfilePage()),
                ),
                const SizedBox(height: LivoraTokens.space12),
                LvSearchField(
                  hint: 'Search area, college or office',
                  onTap: nav.startSearch,
                  onMap: () => openPinSearch(context),
                ),
                const SizedBox(height: LivoraTokens.space12),
                LvIconRow([
                  for (final category in const [
                    'room',
                    'hostel',
                    'flatmate',
                    'service',
                  ])
                    (
                      icon: CategoryStyle.of(category).icon,
                      label: CategoryStyle.of(category).label,
                      color: CategoryStyle.of(category).accent(context),
                      onTap: () => nav.browse(category),
                    ),
                ]),
                BrandBanners(
                  key: ValueKey('banners$_refreshes'),
                  placement: 'home',
                ),
                if (_userLoaded) ...[
                  NextStepCard(prefs: prefs),
                  if (prefs.goal != 'business') ...[
                    RecentSection(key: ValueKey('recent$_refreshes')),
                    _listings(
                      'room',
                      prefs.hasPlace ? 'Rooms that fit$near' : 'New rooms',
                      prefs,
                    ),
                    _budgets(),
                    _listings(
                      'hostel',
                      prefs.hasPlace
                          ? 'PGs that fit$near'
                          : 'New PGs and hostels',
                      prefs,
                    ),
                    PeopleSection(
                      key: ValueKey('people$_refreshes'),
                      onSeeAll: () => nav.go(HomeTab.flatmates),
                    ),
                  ],
                ],
                SavedSearchesSection(
                  onOpen: (s) => nav.browse(s.category, filter: s.criteria),
                ),
                ListenableBuilder(
                  listenable: MonetizationResolver(),
                  builder:
                      (context, _) =>
                          MonetizationResolver().shouldShowAds
                              ? const Padding(
                                padding: EdgeInsets.only(
                                  top: LivoraTokens.space24,
                                ),
                                child: SponsoredNativeAdCard(),
                              )
                              : const SizedBox.shrink(),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _listings(
    String category,
    String title,
    OnboardingDraft prefs,
  ) => NearbyListings(
    key: ValueKey('$category$_refreshes'),
    category: category,
    prefs: prefs,
    title: title,
    emptyMessage:
        prefs.hasPlace
            ? 'Nothing in your area and budget yet. Tap your area at the top to widen it.'
            : 'Nothing listed yet.',
    onSeeAll: () => widget.nav.browse(category),
  );

  Widget _budgets() {
    final t = context.tokens;
    return LvSection(
      title: 'Rooms by budget',
      child: LvRail(
        children: [
          for (final (label, filter) in const [
            ('Under ₹8,000', FilterCriteria(maxBudget: 8000)),
            (
              '₹8,000 to ₹15,000',
              FilterCriteria(minBudget: 8000, maxBudget: 15000),
            ),
            (
              '₹15,000 to ₹25,000',
              FilterCriteria(minBudget: 15000, maxBudget: 25000),
            ),
            ('₹25,000 and up', FilterCriteria(minBudget: 25000)),
          ])
            ActionChip(
              label: Text(label),
              labelStyle: t.body.copyWith(fontWeight: FontWeight.w500),
              backgroundColor: CategoryStyle.room.tint(context),
              side: BorderSide.none,
              shape: const StadiumBorder(),
              onPressed: () => widget.nav.browse('room', filter: filter),
            ),
        ],
      ),
    );
  }
}
