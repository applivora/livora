import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:buddy/api/map_location_picker.dart';
import 'package:buddy/config/livora_tokens.dart';
import 'package:buddy/screens/home/features_map_search_page.dart';
import 'package:buddy/screens/payment/premium_plans_page.dart';
import 'package:buddy/services/membership_service.dart';
import 'package:buddy/widgets/livora/lv_button.dart';

/// Search around a pin. Needs Precision Pro; others see what it offers.
Future<void> openPinSearch(BuildContext context) async {
  final plan = await MembershipService().getCurrentPlan();
  if (!context.mounted) return;
  if (plan?['planId'] != 'plan_precision_pro') {
    await showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: context.tokens.bg,
      builder: (_) => const _ProSheet(),
    );
    return;
  }
  final result = await Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => MapLocationPicker(showRadiusPicker: true),
    ),
  );
  if (!context.mounted || result is! Map) return;
  final center = result['location'];
  final radius = result['radius'];
  if (center == null || radius == null) return;
  await Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => FeaturesMapSearchPage(center: center, radiusKm: radius),
    ),
  );
}

typedef _Price = ({double? pay, double? original});

/// Same source and field order as PremiumPlansPage.
Future<_Price> _proPrice() async {
  try {
    final doc =
        await FirebaseFirestore.instance
            .collection('plan_prices')
            .doc('precision_pro')
            .get();
    final data = doc.data();
    double? read(String key) => (data?[key] as num?)?.toDouble();
    final actual = read('actual_price') ?? read('amount') ?? read('price');
    final discounted = read('discounted_price');
    if (discounted != null &&
        discounted > 0 &&
        (actual == null || discounted < actual)) {
      return (pay: discounted, original: actual);
    }
    return (pay: actual, original: null);
  } catch (e) {
    debugPrint('Could not load the Precision Pro price: $e');
    return (pay: null, original: null);
  }
}

String _rupees(double v) =>
    '₹${v == v.roundToDouble() ? v.toInt() : v.toStringAsFixed(2)}';

class _ProSheet extends StatefulWidget {
  const _ProSheet();

  @override
  State<_ProSheet> createState() => _ProSheetState();
}

class _ProSheetState extends State<_ProSheet> {
  late final Future<_Price> _price = _proPrice();

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(LivoraTokens.space24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('Search on the map', style: t.title),
          const SizedBox(height: LivoraTokens.space8),
          Text('Included with Precision Pro:', style: t.body),
          const SizedBox(height: LivoraTokens.space8),
          Text('📍 Drop a pin and search around it', style: t.body),
          Text('💬 Unlimited chats and calls for 1 month', style: t.body),
          const SizedBox(height: LivoraTokens.space24),
          FutureBuilder(
            future: _price,
            builder: (context, snapshot) {
              final price = snapshot.data;
              final pay = price?.pay;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (price?.original case final original?)
                    Text(
                      'Usually ${_rupees(original)}',
                      style: t.label,
                      textAlign: TextAlign.center,
                    ),
                  LvButton(
                    label:
                        pay == null
                            ? 'See plans'
                            : 'Get Precision Pro for ${_rupees(pay)}',
                    onPressed: () async {
                      final navigator = Navigator.of(context);
                      navigator.pop();
                      navigator.push(
                        MaterialPageRoute(builder: (_) => PremiumPlansPage()),
                      );
                    },
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
