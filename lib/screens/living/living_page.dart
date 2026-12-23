import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:buddy/config/category_style.dart';
import 'package:buddy/config/livora_tokens.dart';
import 'package:buddy/models/filter_criteria.dart';
import 'package:buddy/models/house.dart';
import 'package:buddy/models/listing_view.dart' show rupees;
import 'package:buddy/models/living.dart';
import 'package:buddy/models/onboarding_draft.dart';
import 'package:buddy/screens/home/home_nav.dart';
import 'package:buddy/screens/living/bills_screen.dart';
import 'package:buddy/screens/living/checklist_screen.dart';
import 'package:buddy/screens/living/house_sheets.dart';
import 'package:buddy/screens/living/receipt_screen.dart';
import 'package:buddy/screens/living/split_screen.dart';
import 'package:buddy/services/house_service.dart';
import 'package:buddy/services/living_service.dart';
import 'package:buddy/services/user_doc.dart';
import 'package:buddy/widgets/ios_tab_bar.dart';
import 'package:buddy/widgets/listing/nearby_listings.dart';
import 'package:buddy/widgets/livora/lv_button.dart';
import 'package:buddy/widgets/livora/lv_section.dart';
import 'package:buddy/widgets/livora/lv_skeleton.dart';
import 'package:buddy/widgets/living/house_cards.dart';
import 'package:buddy/widgets/brand_banners.dart';

/// Life at home: rent, bills and chores shared with flatmates, and help nearby.
class LivingPage extends StatefulWidget {
  final HomeNav nav;

  const LivingPage({super.key, required this.nav});

  @override
  State<LivingPage> createState() => _LivingPageState();
}

class _LivingPageState extends State<LivingPage> {
  StreamSubscription<Map<String, dynamic>?>? _userSub;
  OnboardingDraft _prefs = OnboardingDraft();
  List<LivingPartner> _partners = const [];
  bool _ready = false;
  String _name = '';

  StreamSubscription<House?>? _houseSub;
  final _homeSubs = <StreamSubscription<Object?>>[];
  House? _house;
  bool _houseChecked = false;
  List<Expense> _bills = const [];
  List<Chore> _chores = const [];

  @override
  void initState() {
    super.initState();
    _houseSub = HouseService.mine().listen(
      _useHouse,
      onError: (Object e) {
        debugPrint('Could not read home: $e');
        if (mounted) setState(() => _houseChecked = true);
      },
    );
    _userSub = watchUserDoc().listen(
      (data) {
        _name = '${data?['username'] ?? data?['name'] ?? ''}'.trim();
        _use(OnboardingDraft.fromPrefs(data?['prefs']));
      },
      onError: (Object e) {
        debugPrint('Could not read preferences: $e');
        _use(_prefs);
      },
    );
  }

  @override
  void dispose() {
    _userSub?.cancel();
    _houseSub?.cancel();
    _stopHome();
    super.dispose();
  }

  void _stopHome() {
    for (final sub in _homeSubs) {
      sub.cancel();
    }
    _homeSubs.clear();
  }

  void _useHouse(House? house) {
    if (!mounted) return;
    if (house?.id != _house?.id) {
      _stopHome();
      _bills = const [];
      _chores = const [];
      if (house != null) {
        void failed(Object e) => debugPrint('Could not read home: $e');
        _homeSubs.addAll([
          HouseService.expenses(
            house,
          ).listen((b) => setState(() => _bills = b), onError: failed),
          HouseService.chores(
            house,
          ).listen((c) => setState(() => _chores = c), onError: failed),
        ]);
      }
    }
    setState(() {
      _house = house;
      _houseChecked = true;
    });
  }

  Future<void> _use(OnboardingDraft prefs) async {
    if (!mounted) return;
    final changed =
        !_ready ||
        prefs.cityId != _prefs.cityId ||
        prefs.persona != _prefs.persona;
    setState(() {
      _prefs = prefs;
      _ready = true;
    });
    if (!changed) return;
    final partners = await LivingService.partners(
      cityId: prefs.cityId,
      persona: prefs.persona,
    );
    if (mounted) setState(() => _partners = partners);
  }

  void _services(String type) =>
      widget.nav.browse('service', filter: FilterCriteria(roomType: type));

  void _say(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  String get _me => FirebaseAuth.instance.currentUser?.uid ?? '';
  String get _myName {
    final name = _name.isEmpty ? 'Flatmate' : _name;
    return name.length > 40 ? name.substring(0, 40) : name;
  }

  void _open(Widget screen) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => screen));

  Future<void> _try(Future<void> Function() change) async {
    try {
      await change();
    } catch (e) {
      debugPrint('Could not change home: $e');
      _say('Could not save. Try again.');
    }
  }

  Future<bool> _sure(String title, String text, String action) async =>
      await showDialog<bool>(
        context: context,
        builder:
            (context) => AlertDialog(
              title: Text(title),
              content: Text(text),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('Cancel'),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: Text(action),
                ),
              ],
            ),
      ) ??
      false;

  Future<void> _leave(House h) async {
    final mine = balances(_bills)[_me] ?? 0;
    final money =
        mine == 0
            ? ''
            : mine > 0
            ? 'You are still owed ${rupees(mine)}. '
            : 'You still owe ${rupees(-mine)}. ';
    if (await _sure(
      'Leave ${h.name}?',
      '${money}Your past bills stay with the others.',
      'Leave',
    )) {
      await _try(() => HouseService.leave(h));
    }
  }

  Future<void> _settle(
    House h,
    ({String from, String to, int amount}) p,
  ) async {
    final other = h.nameOf(p.from == _me ? p.to : p.from);
    if (await _sure(
      'Mark as settled?',
      p.from == _me
          ? 'You paid $other ${rupees(p.amount)}. Livora only keeps the note, it does not move money.'
          : '$other paid you ${rupees(p.amount)}. Livora only keeps the note, it does not move money.',
      'Settled',
    )) {
      await _try(
        () => HouseService.addExpense(
          h,
          Expense(
            what: 'Settled up',
            amount: p.amount,
            paidBy: p.from,
            split: [p.to],
            settle: true,
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final house = _house;
    return SafeArea(
      bottom: false,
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
              if (house != null)
                ..._home(house)
              else ...[
                Semantics(
                  header: true,
                  child: Text('Living', style: t.display),
                ),
                const SizedBox(height: LivoraTokens.space16),
                if (_houseChecked)
                  HouseInvite(
                    onCreate: () => showHouseSheet(context, myName: _myName),
                    onJoin: () => showJoinSheet(context, myName: _myName),
                  )
                else
                  const LvSkeleton(height: 260),
              ],
              LvSection(
                title: 'Get help at home',
                action: 'All services',
                onAction:
                    () => widget.nav.browse(
                      'service',
                      filter: FilterCriteria.empty,
                    ),
                child: LvIconRow([
                  for (final (type, label) in const [
                    ('Mess', 'Food'),
                    ('Laundry', 'Laundry'),
                    ('Cleaning', 'Cleaning'),
                    ('Repairs', 'Repairs'),
                  ])
                    (
                      icon: serviceIcon(type),
                      label: label,
                      color: CategoryStyle.service.accent(context),
                      onTap: () => _services(type),
                    ),
                ]),
              ),
              const BrandBanners(placement: 'living'),
              LvSection(
                title: 'Handy tools',
                child: LvTileGrid(
                  children: [
                    LvTile(
                      icon: Icons.description_outlined,
                      title: 'Rent receipt',
                      subtitle: 'For your HRA claim',
                      onTap:
                          () => _open(
                            ReceiptScreen(
                              tenant: _name,
                              rent:
                                  house?.memberIds.length == 1
                                      ? house?.rentAmount
                                      : null,
                            ),
                          ),
                    ),
                    LvTile(
                      icon: Icons.checklist,
                      title: 'Move-in checklist',
                      subtitle: 'Nothing forgotten',
                      onTap:
                          () => _open(ChecklistScreen(persona: _prefs.persona)),
                    ),
                    LvTile(
                      icon: Icons.calculate_outlined,
                      title: 'Quick split',
                      subtitle: 'With people outside your home',
                      onTap: () => _open(const SplitScreen()),
                    ),
                  ],
                ),
              ),
              if (_partners.isNotEmpty)
                LvSection(
                  title: 'For your home',
                  child: Column(
                    children: [
                      for (final p in _partners)
                        Padding(
                          padding: const EdgeInsets.only(
                            bottom: LivoraTokens.space12,
                          ),
                          child: _partnerTile(p),
                        ),
                    ],
                  ),
                ),
              if (_ready)
                NearbyListings(
                  category: 'service',
                  prefs: _prefs,
                  title: 'Food near you',
                  where: (d) => d['serviceType'] == 'Mess',
                  useBudget: false, // The saved budget is for rent
                  hideWhenEmpty: true,
                  onSeeAll: () => _services('Mess'),
                ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _home(House h) => [
    HouseHeader(
      house: h,
      me: _me,
      onInvite:
          () => Share.share(
            'Join "${h.name}" on Livora to share rent, bills and chores. '
            'Open the Living tab, tap Join with a code, and enter ${h.id}',
          ),
      onEdit: () => showHouseSheet(context, house: h, myName: _myName),
      onLeave: () => _leave(h),
    ),
    const SizedBox(height: LivoraTokens.space16),
    RentCard(
      house: h,
      me: _me,
      now: DateTime.now(),
      onSetUp: () => showHouseSheet(context, house: h, myName: _myName),
      onPaid:
          (month, paid) => _try(() => HouseService.setRentPaid(h, month, paid)),
    ),
    LvSection(
      title: 'Bills',
      action: _bills.isEmpty ? null : 'See all',
      onAction: () => _open(BillsScreen(house: h, me: _me)),
      child: Column(
        children: [
          MoneyCard(
            house: h,
            me: _me,
            expenses: _bills,
            onAdd: () => showBillSheet(context, h, _me),
            onSettle: (p) => _settle(h, p),
          ),
          for (final e in _bills.take(3))
            ExpenseRow(house: h, me: _me, expense: e),
        ],
      ),
    ),
    LvSection(
      title: 'Chores',
      child: ChoresCard(
        house: h,
        me: _me,
        chores: _chores,
        onAdd: () => showChoreSheet(context, h),
        onDone: (c) => _try(() => HouseService.finishChore(h, c)),
        onDelete: (c) async {
          if (await _sure(
            'Remove "${c.title}"?',
            'It goes away for everyone in the home.',
            'Remove',
          )) {
            await _try(() => HouseService.deleteChore(h, c));
          }
        },
      ),
    ),
  ];

  Widget _partnerTile(LivingPartner p) {
    final t = context.tokens;
    return LvCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(p.name, style: t.heading),
          if (p.tagline.isNotEmpty) Text(p.tagline, style: t.body),
          if (p.isPaidPartner) Text('Partner link', style: t.label),
          const SizedBox(height: LivoraTokens.space8),
          LvButton(
            label: 'Open ${p.name} ↗',
            style: LvButtonStyle.secondary,
            onPressed: () async {
              if (!await LivingService.openPartner(p, _prefs.cityId)) {
                _say('Could not open ${p.name}.');
              }
            },
          ),
        ],
      ),
    );
  }
}
