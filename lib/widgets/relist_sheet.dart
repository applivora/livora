import 'package:flutter/material.dart';
import 'package:buddy/config/livora_tokens.dart';
import 'package:buddy/services/listing_plans.dart';
import 'package:buddy/widgets/common/plan_selection_card.dart';
import 'package:buddy/widgets/livora/lv_button.dart';
import 'package:buddy/widgets/livora/lv_money_field.dart';

/// Asks how long a listing should stay up. Returns the chosen plan, or null.
Future<String?> showRelistSheet(
  BuildContext context, {
  required String type,
  required bool isLive,
}) => showModalBottomSheet<String>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  backgroundColor: context.tokens.surface,
  builder:
      (_) => RelistSheet(
        isLive: isLive,
        loadPlans: () => ListingPlans.load(ListingPlans.serviceFor[type]!),
      ),
);

class RelistSheet extends StatefulWidget {
  final bool isLive;
  final Future<Map<String, PlanPrice>> Function() loadPlans;

  const RelistSheet({super.key, required this.isLive, required this.loadPlans});

  @override
  State<RelistSheet> createState() => _RelistSheetState();
}

class _RelistSheetState extends State<RelistSheet> {
  Map<String, PlanPrice>? _plans;
  String? _plan;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    try {
      final plans = {
        for (final e in (await widget.loadPlans()).entries)
          if (e.value.payable > 0) e.key: e.value,
      };
      if (!mounted) return;
      setState(() {
        _plans = plans;
        _plan = plans.keys.firstOrNull;
      });
    } catch (e) {
      debugPrint('Could not load plan prices: $e');
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final price = _plans?[_plan]?.payable;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        LivoraTokens.space24,
        0,
        LivoraTokens.space24,
        LivoraTokens.space24,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('How long should it stay up?', style: t.title),
          const SizedBox(height: LivoraTokens.space8),
          Text(
            widget.isLive
                ? 'The new days are added to the time you have left.'
                : 'Your listing goes live again once the payment is confirmed.',
            style: t.body,
          ),
          const SizedBox(height: LivoraTokens.space16),
          if (_failed)
            LvButton(
              label: 'Could not load prices. Retry',
              style: LvButtonStyle.secondary,
              onPressed: _load,
            )
          else if (_plans == null)
            const Center(child: CircularProgressIndicator())
          else
            for (final e in _plans!.entries)
              Padding(
                padding: const EdgeInsets.only(bottom: LivoraTokens.space12),
                child: PlanSelectionCard(
                  planName: e.key,
                  actualPrice: e.value.actual,
                  discountedPrice: e.value.discounted,
                  isSelected: _plan == e.key,
                  onSelect: () => setState(() => _plan = e.key),
                ),
              ),
          LvButton(
            label:
                price == null ? 'Pay' : 'Pay ₹${formatIndian(price.round())}',
            onPressed:
                price == null ? null : () async => Navigator.pop(context, _plan),
          ),
        ],
      ),
    );
  }
}
