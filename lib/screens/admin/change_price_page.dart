import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:buddy/config/theme.dart';

/// Admin screen for editing listing-service and premium-plan prices.
///
/// Firestore layout (unchanged from the old dialog):
///  - Listing services: plan_prices/{service}/day_wise_prices/{duration}
///      { actual_price, discounted_price }
///  - Premium plans:    plan_prices/{plan}
///      { price, discounted_price }
class ChangePricePage extends StatefulWidget {
  const ChangePricePage({super.key});

  @override
  State<ChangePricePage> createState() => _ChangePricePageState();
}

class _PriceOption {
  final String id;
  final String label;
  final IconData icon;
  const _PriceOption(this.id, this.label, this.icon);
}

class _ChangePricePageState extends State<ChangePricePage> {
  static const _services = [
    _PriceOption('list_room', 'Room listing', Icons.meeting_room_outlined),
    _PriceOption('list_hostelpg', 'Hostel / PG', Icons.apartment_outlined),
    _PriceOption('room_request', 'Room request', Icons.search_rounded),
    _PriceOption('list_service', 'Service listing', Icons.handyman_outlined),
  ];

  static const _plans = [
    _PriceOption('express_hunt', 'Express Hunt', Icons.bolt_rounded),
    _PriceOption('prime_seeker', 'Prime Seeker', Icons.star_outline_rounded),
    _PriceOption('precision_pro', 'Precision Pro', Icons.diamond_outlined),
  ];

  static const _durations = ['1 day', '7 days', '15 days', '1 month'];

  bool _isPremium = false;
  String? _selected;
  String? _duration;

  final _actualCtrl = TextEditingController();
  final _discountCtrl = TextEditingController();

  bool _loading = false;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _actualCtrl.addListener(_onPriceChanged);
    _discountCtrl.addListener(_onPriceChanged);
  }

  @override
  void dispose() {
    _actualCtrl.dispose();
    _discountCtrl.dispose();
    super.dispose();
  }

  void _onPriceChanged() => setState(() => _error = _validate());

  bool get _readyToEdit =>
      _selected != null && (_isPremium || _duration != null);

  double? get _actual => double.tryParse(_actualCtrl.text.trim());
  double? get _discounted => double.tryParse(_discountCtrl.text.trim());

  String? _validate() {
    if (_actualCtrl.text.isEmpty && _discountCtrl.text.isEmpty) return null;
    final a = _actual;
    final d = _discounted;
    if (a == null || a <= 0) return 'Enter a valid actual price';
    if (_discountCtrl.text.isNotEmpty && (d == null || d < 0)) {
      return 'Enter a valid discounted price';
    }
    if (d != null && d > a) {
      return 'Discounted price can\'t be higher than the actual price';
    }
    return null;
  }

  void _switchType(bool premium) {
    if (premium == _isPremium) return;
    setState(() {
      _isPremium = premium;
      _selected = null;
      _duration = null;
      _actualCtrl.clear();
      _discountCtrl.clear();
      _error = null;
    });
  }

  Future<void> _loadPrices() async {
    if (!_readyToEdit) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final col = FirebaseFirestore.instance.collection('plan_prices');
      final doc =
          _isPremium
              ? await col.doc(_selected).get()
              : await col
                  .doc(_selected)
                  .collection('day_wise_prices')
                  .doc(_duration)
                  .get();
      final data = doc.data();
      _actualCtrl.text = _fmt(
        _isPremium
            ? (data?['actual_price'] ?? data?['amount'] ?? data?['price'])
            : data?['actual_price'],
      );
      _discountCtrl.text = _fmt(data?['discounted_price']);
    } catch (e) {
      _actualCtrl.clear();
      _discountCtrl.clear();
      if (mounted) _snack('Couldn\'t load current price: $e', error: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _fmt(dynamic v) {
    if (v == null) return '';
    final n = v is num ? v : num.tryParse(v.toString());
    if (n == null) return '';
    return n == n.roundToDouble() ? n.toInt().toString() : n.toString();
  }

  Future<void> _save() async {
    final err =
        _validate() ?? (_actual == null ? 'Enter the actual price' : null);
    if (err != null) {
      setState(() => _error = err);
      return;
    }
    final actual = _actual!;
    final discounted = _discounted ?? actual;

    setState(() => _saving = true);
    try {
      final col = FirebaseFirestore.instance.collection('plan_prices');
      if (_isPremium) {
        // Write both field names: PremiumPlansPage reads `actual_price`
        // before `price`, so a stale `actual_price` would otherwise win.
        await col.doc(_selected).set({
          'price': actual,
          'actual_price': actual,
          'discounted_price': discounted,
        }, SetOptions(merge: true));
      } else {
        await col
            .doc(_selected)
            .collection('day_wise_prices')
            .doc(_duration)
            .set({
              'actual_price': actual,
              'discounted_price': discounted,
            }, SetOptions(merge: true));
      }
      HapticFeedback.mediumImpact();
      if (mounted) _snack('Price updated');
    } catch (e) {
      if (mounted) _snack('Error updating price: $e', error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _snack(String msg, {bool error = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        behavior: SnackBarBehavior.floating,
        backgroundColor: error ? Colors.red.shade700 : Colors.green.shade700,
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // UI
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final options = _isPremium ? _plans : _services;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Change Prices'),
        centerTitle: true,
        elevation: 0,
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            _segmented(isDark),
            const SizedBox(height: 24),
            _sectionTitle(_isPremium ? 'Premium plan' : 'Listing service'),
            const SizedBox(height: 10),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 2.6,
              children: [
                for (final o in options)
                  _optionTile(o, isDark, selected: _selected == o.id),
              ],
            ),
            if (!_isPremium) ...[
              const SizedBox(height: 24),
              _sectionTitle('Duration'),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final d in _durations)
                    ChoiceChip(
                      label: Text(d),
                      selected: _duration == d,
                      showCheckmark: false,
                      selectedColor: BuddyTheme.primaryColor,
                      labelStyle: TextStyle(
                        fontWeight: FontWeight.w600,
                        color:
                            _duration == d
                                ? Colors.white
                                : theme.textTheme.bodyMedium?.color,
                      ),
                      shape: StadiumBorder(
                        side: BorderSide(
                          color:
                              _duration == d
                                  ? BuddyTheme.primaryColor
                                  : theme.dividerColor,
                        ),
                      ),
                      onSelected:
                          _selected == null
                              ? null
                              : (_) {
                                setState(() => _duration = d);
                                _loadPrices();
                              },
                    ),
                ],
              ),
              if (_selected == null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    'Pick a service first',
                    style: theme.textTheme.bodySmall,
                  ),
                ),
            ],
            const SizedBox(height: 28),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
              child:
                  _readyToEdit
                      ? _priceCard(theme, isDark)
                      : _hint(theme, isDark),
            ),
          ],
        ),
      ),
    );
  }

  Widget _segmented(bool isDark) {
    Widget seg(String label, bool premium) {
      final active = _isPremium == premium;
      return Expanded(
        child: GestureDetector(
          onTap: () => _switchType(premium),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
              color:
                  active
                      ? (isDark ? const Color(0xFF3A3A3C) : Colors.white)
                      : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
              boxShadow:
                  active
                      ? const [
                        BoxShadow(
                          color: Color(0x1F000000),
                          blurRadius: 6,
                          offset: Offset(0, 2),
                        ),
                      ]
                      : null,
            ),
            alignment: Alignment.center,
            child: Text(
              label,
              style: TextStyle(
                fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                fontSize: 14,
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1C1C1E) : const Color(0xFFEFEFF4),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [seg('Listing services', false), seg('Premium plans', true)],
      ),
    );
  }

  Widget _sectionTitle(String t) => Text(
    t.toUpperCase(),
    style: TextStyle(
      fontSize: 12,
      fontWeight: FontWeight.w600,
      letterSpacing: 0.8,
      color: Theme.of(context).textTheme.bodySmall?.color,
    ),
  );

  Widget _optionTile(_PriceOption o, bool isDark, {required bool selected}) {
    final base = isDark ? const Color(0xFF1C1C1E) : Colors.white;
    return Material(
      color: selected ? BuddyTheme.primaryColor.withValues(alpha: 0.12) : base,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () {
          setState(() {
            _selected = o.id;
            if (!_isPremium) _duration ??= _durations.first;
          });
          _loadPrices();
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color:
                  selected
                      ? BuddyTheme.primaryColor
                      : (isDark ? Colors.white12 : Colors.black12),
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Row(
            children: [
              Icon(
                o.icon,
                size: 22,
                color: selected ? BuddyTheme.primaryColor : null,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  o.label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _hint(ThemeData theme, bool isDark) {
    return Container(
      key: const ValueKey('hint'),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1C1C1E) : const Color(0xFFF6F6F8),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Icon(Icons.touch_app_outlined, color: theme.hintColor),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              _isPremium
                  ? 'Select a premium plan to see and edit its price.'
                  : 'Select a service and duration to see and edit its price.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.hintColor,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _priceCard(ThemeData theme, bool isDark) {
    final a = _actual;
    final d = _discounted;
    final showPreview = a != null && a > 0 && _error == null;
    final finalPrice = d ?? a;
    final percentOff =
        (a != null && d != null && a > 0 && d < a)
            ? ((a - d) / a * 100).round()
            : 0;

    return Container(
      key: const ValueKey('card'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1C1C1E) : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: isDark ? Colors.white12 : Colors.black12),
      ),
      child:
          _loading
              ? const Padding(
                padding: EdgeInsets.symmetric(vertical: 40),
                child: Center(child: CircularProgressIndicator()),
              )
              : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _sectionTitle('Price'),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(child: _priceField(_actualCtrl, 'Actual price')),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _priceField(_discountCtrl, 'Discounted price'),
                      ),
                    ],
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      _error!,
                      style: TextStyle(
                        color: Colors.red.shade400,
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                  if (showPreview) ...[
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: BuddyTheme.primaryColor.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          Text('Users pay', style: theme.textTheme.bodySmall),
                          const Spacer(),
                          if (percentOff > 0) ...[
                            Text(
                              '₹${_fmt(a)}',
                              style: theme.textTheme.bodySmall?.copyWith(
                                decoration: TextDecoration.lineThrough,
                              ),
                            ),
                            const SizedBox(width: 8),
                          ],
                          Text(
                            '₹${_fmt(finalPrice)}',
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          if (percentOff > 0) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.green.shade600,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                '$percentOff% off',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),
                  SizedBox(
                    height: 50,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: BuddyTheme.primaryColor,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: (_saving || _error != null) ? null : _save,
                      child:
                          _saving
                              ? const SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.5,
                                  color: Colors.white,
                                ),
                              )
                              : const Text(
                                'Save price',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                    ),
                  ),
                ],
              ),
    );
  }

  Widget _priceField(TextEditingController c, String label) {
    return TextField(
      controller: c,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [
        FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}')),
      ],
      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
      decoration: InputDecoration(
        labelText: label,
        prefixText: '₹ ',
        filled: true,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 14,
        ),
      ),
    );
  }
}
