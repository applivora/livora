import 'package:cloud_firestore/cloud_firestore.dart';

class PlanPrice {
  final double actual;
  final double discounted;

  const PlanPrice(this.actual, [this.discounted = 0]);

  /// What the server charges: the discount only when it is lower.
  double get payable =>
      discounted > 0 && discounted < actual ? discounted : actual;
}

/// Listing plan prices, keyed by the plan id sent to the payment function.
class ListingPlans {
  /// Price list in `plan_prices` for each listing type, as on the server.
  static const serviceFor = {
    'room': 'list_room',
    'flatmate': 'room_request',
    'hostel': 'list_hostelpg',
    'service': 'list_service',
  };

  static const _planKeys = {
    '1 day': '1Day',
    '7 days': '7Day',
    '15 days': '15Day',
    '1 month': '1Month',
  };

  /// Used when no prices are configured; the server has the same fallback.
  static const _fallback = {
    '1Day': PlanPrice(29),
    '7Day': PlanPrice(149),
    '15Day': PlanPrice(249),
    '1Month': PlanPrice(399),
  };

  static Future<Map<String, PlanPrice>> load(String service) async {
    final snapshot =
        await FirebaseFirestore.instance
            .collection('plan_prices')
            .doc(service)
            .collection('day_wise_prices')
            .get();
    if (snapshot.docs.isEmpty) return _fallback;
    final byId = {for (final d in snapshot.docs) d.id: d.data()};
    double read(dynamic v) => v is num ? v.toDouble() : 0;
    return {
      for (final e in _planKeys.entries)
        if (byId[e.key] case final data?)
          e.value: PlanPrice(
            read(data['actual_price']),
            read(data['discounted_price']),
          ),
    };
  }

  static double? lowest(Map<String, PlanPrice> plans) {
    final prices = plans.values.map((p) => p.payable).where((p) => p > 0);
    return prices.isEmpty ? null : prices.reduce((a, b) => a < b ? a : b);
  }
}
