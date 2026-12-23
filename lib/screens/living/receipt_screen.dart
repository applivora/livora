import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:share_plus/share_plus.dart';
import 'package:buddy/config/livora_tokens.dart';
import 'package:buddy/models/listing_view.dart' show rupees;
import 'package:buddy/utils/date_helper.dart';
import 'package:buddy/widgets/livora/lv_button.dart';
import 'package:buddy/widgets/livora/lv_money_field.dart';

const _months = [
  'January', 'February', 'March', 'April', 'May', 'June', 'July', //
  'August', 'September', 'October', 'November', 'December',
];

/// Fills in a rent receipt to print or send to the owner for a signature.
/// Nothing typed here is saved or uploaded.
class ReceiptScreen extends StatefulWidget {
  final String tenant;
  final int? rent;

  const ReceiptScreen({super.key, this.tenant = '', this.rent});

  @override
  State<ReceiptScreen> createState() => _ReceiptScreenState();
}

class _ReceiptScreenState extends State<ReceiptScreen> {
  late final _tenant = TextEditingController(text: widget.tenant);
  late final _amount = TextEditingController(
    text: widget.rent == null ? '' : formatIndian(widget.rent!),
  );
  final _owner = TextEditingController();
  final _pan = TextEditingController();
  final _address = TextEditingController();
  final _paper = GlobalKey();
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);

  List<TextEditingController> get _all => [
    _tenant,
    _amount,
    _owner,
    _pan,
    _address,
  ];

  @override
  void dispose() {
    for (final c in _all) {
      c.dispose();
    }
    super.dispose();
  }

  bool get _ready =>
      (parseMoney(_amount.text) ?? 0) > 0 &&
      [_tenant, _owner, _address].every((c) => c.text.trim().isNotEmpty);

  Future<void> _share() async {
    try {
      final paper =
          _paper.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await paper.toImage(pixelRatio: 3);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      await Share.shareXFiles(
        [XFile.fromData(bytes!.buffer.asUint8List(), mimeType: 'image/png')],
        fileNameOverrides: ['rent-receipt.png'],
      );
    } catch (e) {
      debugPrint('Could not share receipt: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not share the receipt.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final now = DateTime.now();
    Widget field(TextEditingController c, String label, {bool caps = false}) =>
        Padding(
          padding: const EdgeInsets.only(bottom: LivoraTokens.space12),
          child: TextField(
            controller: c,
            maxLength: 120,
            textCapitalization:
                caps ? TextCapitalization.characters : TextCapitalization.words,
            decoration: InputDecoration(labelText: label, counterText: ''),
          ),
        );
    return Scaffold(
      backgroundColor: t.bg,
      appBar: AppBar(title: const Text('Rent receipt')),
      body: ListenableBuilder(
        listenable: Listenable.merge(_all),
        builder:
            (context, _) => Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: ListView(
                  padding: const EdgeInsets.all(LivoraTokens.space16),
                  children: [
                    Text(
                      'For your HRA claim at work. Ask the owner to sign it. '
                      'Nothing you type here is saved.',
                      style: t.body.copyWith(color: t.textSecondary),
                    ),
                    const SizedBox(height: LivoraTokens.space16),
                    field(_tenant, 'Your name'),
                    field(_owner, "Owner's name"),
                    field(_address, 'Address of the home'),
                    LvMoneyField(controller: _amount, label: 'Rent you paid'),
                    const SizedBox(height: LivoraTokens.space12),
                    DropdownButtonFormField<DateTime>(
                      value: _month,
                      decoration: const InputDecoration(labelText: 'Month'),
                      items: [
                        for (var i = 0; i < 12; i++)
                          if (DateTime(now.year, now.month - i) case final m)
                            DropdownMenuItem(
                              value: m,
                              child: Text('${_months[m.month - 1]} ${m.year}'),
                            ),
                      ],
                      onChanged: (m) => setState(() => _month = m ?? _month),
                    ),
                    const SizedBox(height: LivoraTokens.space12),
                    field(
                      _pan,
                      "Owner's PAN (if your employer asks)",
                      caps: true,
                    ),
                    const SizedBox(height: LivoraTokens.space12),
                    RepaintBoundary(
                      key: _paper,
                      child: RentReceipt(
                        tenant: _tenant.text.trim(),
                        owner: _owner.text.trim(),
                        address: _address.text.trim(),
                        pan: _pan.text.trim(),
                        amount: parseMoney(_amount.text) ?? 0,
                        month: _month,
                        date: now,
                      ),
                    ),
                    const SizedBox(height: LivoraTokens.space16),
                    LvButton(
                      label: 'Share receipt',
                      icon: Icons.ios_share,
                      onPressed: _ready ? _share : null,
                    ),
                  ],
                ),
              ),
            ),
      ),
    );
  }
}

/// The receipt itself: dark on white in both themes, like paper.
class RentReceipt extends StatelessWidget {
  final String tenant;
  final String owner;
  final String address;
  final String pan;
  final int amount;
  final DateTime month;
  final DateTime date;

  const RentReceipt({
    super.key,
    required this.tenant,
    required this.owner,
    required this.address,
    required this.pan,
    required this.amount,
    required this.month,
    required this.date,
  });

  @override
  Widget build(BuildContext context) {
    const t = LivoraTokens.light;
    String or(String text, String blank) => text.isEmpty ? blank : text;
    return Container(
      padding: const EdgeInsets.all(LivoraTokens.space24),
      decoration: BoxDecoration(
        color: t.surface,
        border: Border.all(color: t.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Rent receipt', style: t.title),
          Text('Date: ${DateHelper.formatDate(date)}', style: t.label),
          const SizedBox(height: LivoraTokens.space16),
          Text(
            'Received ${rupees(amount)} from ${or(tenant, 'your name')} as rent '
            'for ${_months[month.month - 1]} ${month.year}, for the home at '
            '${or(address, 'the address')}.',
            style: t.body,
          ),
          const SizedBox(height: LivoraTokens.space32),
          Container(width: 180, height: 1, color: t.textPrimary),
          const SizedBox(height: LivoraTokens.space4),
          Text('Signature of the owner', style: t.label),
          Text(or(owner, "Owner's name"), style: t.heading),
          if (pan.isNotEmpty) Text('PAN: ${pan.toUpperCase()}', style: t.body),
        ],
      ),
    );
  }
}
