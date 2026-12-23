import 'package:flutter/material.dart';
import 'package:buddy/config/livora_tokens.dart';
import 'package:buddy/models/house.dart';
import 'package:buddy/models/living.dart' show splitEqually;
import 'package:buddy/models/listing_view.dart' show rupees;
import 'package:buddy/services/house_service.dart';
import 'package:buddy/widgets/livora/lv_button.dart';
import 'package:buddy/widgets/livora/lv_chip_group.dart';
import 'package:buddy/widgets/livora/lv_money_field.dart';

Future<void> _show(BuildContext context, Widget sheet) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: context.tokens.surface,
      builder: (_) => sheet,
    );

Future<void> showHouseSheet(
  BuildContext context, {
  House? house,
  required String myName,
}) => _show(context, _HouseSheet(house: house, myName: myName));

Future<void> showJoinSheet(BuildContext context, {required String myName}) =>
    _show(context, _JoinSheet(myName: myName));

Future<void> showBillSheet(BuildContext context, House house, String me) =>
    _show(context, BillSheet(house: house, me: me));

Future<void> showChoreSheet(BuildContext context, House house) =>
    _show(context, _ChoreSheet(house: house));

/// Title, fields and one button that saves and closes.
class _Sheet extends StatefulWidget {
  final String title;
  final List<Widget> children;
  final String button;

  /// Null while something is missing.
  final Future<void> Function()? onSave;
  final String problem;

  const _Sheet({
    required this.title,
    required this.children,
    required this.button,
    required this.onSave,
    this.problem = 'Could not save. Check your connection and try again.',
  });

  @override
  State<_Sheet> createState() => _SheetState();
}

class _SheetState extends State<_Sheet> {
  bool _failed = false;

  Future<void> _save() async {
    setState(() => _failed = false);
    try {
      await widget.onSave!().timeout(const Duration(seconds: 15));
      if (mounted) Navigator.pop(context);
    } catch (e) {
      debugPrint('Could not save: $e');
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        LivoraTokens.space16,
        0,
        LivoraTokens.space16,
        LivoraTokens.space16 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(header: true, child: Text(widget.title, style: t.title)),
          const SizedBox(height: LivoraTokens.space16),
          for (final child in widget.children) ...[
            child,
            const SizedBox(height: LivoraTokens.space16),
          ],
          if (_failed)
            Padding(
              padding: const EdgeInsets.only(bottom: LivoraTokens.space12),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  widget.problem,
                  style: t.body.copyWith(color: t.danger),
                ),
              ),
            ),
          LvButton(
            label: widget.button,
            onPressed: widget.onSave == null ? null : _save,
          ),
        ],
      ),
    );
  }
}

class _HouseSheet extends StatefulWidget {
  final House? house;
  final String myName;

  const _HouseSheet({this.house, required this.myName});

  @override
  State<_HouseSheet> createState() => _HouseSheetState();
}

class _HouseSheetState extends State<_HouseSheet> {
  late final _name = TextEditingController(text: widget.house?.name);
  late final _rent = TextEditingController(
    text:
        widget.house?.rentAmount == null
            ? ''
            : formatIndian(widget.house!.rentAmount!),
  );
  late int? _day = widget.house?.rentDay;

  @override
  void dispose() {
    _name.dispose();
    _rent.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final house = widget.house;
    return ValueListenableBuilder(
      valueListenable: _name,
      builder: (context, name, _) {
        Future<void> save() {
          final amount = parseMoney(_rent.text);
          final rent = amount == null || amount == 0 ? null : amount;
          final title = name.text.trim();
          return house == null
              ? HouseService.create(
                name: title,
                myName: widget.myName,
                rentAmount: rent,
                rentDay: _day,
              )
              : HouseService.edit(
                house,
                name: title,
                rentAmount: rent,
                rentDay: _day,
              );
        }

        return _Sheet(
          title: house == null ? 'Set up your home' : 'Edit home',
          button: house == null ? 'Create home' : 'Save',
          onSave: name.text.trim().isEmpty ? null : save,
          children: [
            TextField(
              controller: _name,
              maxLength: 40,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Home name',
                hintText: 'Flat 302',
                counterText: '',
              ),
            ),
            LvMoneyField(
              controller: _rent,
              label: 'Rent for the whole home (optional)',
            ),
            DropdownButtonFormField<int?>(
              value: _day,
              decoration: const InputDecoration(
                labelText: 'Rent is due on (optional)',
              ),
              items: [
                const DropdownMenuItem(value: null, child: Text('Not set')),
                for (var d = 1; d <= 28; d++)
                  DropdownMenuItem(value: d, child: Text('Day $d')),
              ],
              onChanged: (d) => setState(() => _day = d),
            ),
          ],
        );
      },
    );
  }
}

class _JoinSheet extends StatefulWidget {
  final String myName;

  const _JoinSheet({required this.myName});

  @override
  State<_JoinSheet> createState() => _JoinSheetState();
}

class _JoinSheetState extends State<_JoinSheet> {
  final _code = TextEditingController();

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: _code,
    builder:
        (context, code, _) => _Sheet(
          title: 'Join a home',
          button: 'Join',
          problem:
              "That didn't work. Check the code and your connection. A home can have up to 12 people.",
          onSave:
              code.text.trim().length == 8
                  ? () => HouseService.join(code.text, widget.myName)
                  : null,
          children: [
            Text(
              'Ask a flatmate for the 8-letter code in their Living tab.',
              style: context.tokens.body,
            ),
            TextField(
              controller: _code,
              maxLength: 8,
              autocorrect: false,
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(
                labelText: 'Code',
                counterText: '',
              ),
            ),
          ],
        ),
  );
}

class BillSheet extends StatefulWidget {
  final House house;
  final String me;

  const BillSheet({super.key, required this.house, required this.me});

  @override
  State<BillSheet> createState() => _BillSheetState();
}

class _BillSheetState extends State<BillSheet> {
  final _what = TextEditingController();
  final _amount = TextEditingController();
  late String _paidBy = widget.me;
  late Set<String> _split = {...widget.house.memberIds};

  @override
  void dispose() {
    _what.dispose();
    _amount.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final h = widget.house;
    final names = {
      for (final uid in h.memberIds) uid: h.nameOf(uid, me: widget.me),
    };
    return ListenableBuilder(
      listenable: Listenable.merge([_what, _amount]),
      builder: (context, _) {
        final amount = parseMoney(_amount.text) ?? 0;
        final ready =
            _what.text.trim().isNotEmpty && amount > 0 && _split.isNotEmpty;
        return _Sheet(
          title: 'Add a bill',
          button: 'Add bill',
          onSave:
              ready
                  ? () => HouseService.addExpense(
                    h,
                    Expense(
                      what: _what.text.trim(),
                      amount: amount,
                      paidBy: _paidBy,
                      split: [
                        for (final uid in h.memberIds)
                          if (_split.contains(uid)) uid,
                      ],
                    ),
                  )
                  : null,
          children: [
            Wrap(
              spacing: LivoraTokens.space8,
              children: [
                for (final idea in const [
                  'Electricity',
                  'Groceries',
                  'WiFi',
                  'Gas',
                  'Help',
                ])
                  ActionChip(
                    label: Text(idea),
                    labelStyle: t.body,
                    backgroundColor: t.surface,
                    side: BorderSide(color: t.border),
                    onPressed: () => _what.text = idea,
                  ),
              ],
            ),
            TextField(
              controller: _what,
              maxLength: 60,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'What for?',
                counterText: '',
              ),
            ),
            LvMoneyField(controller: _amount, label: 'Amount'),
            if (h.memberIds.length > 1) ...[
              Text('Who paid?', style: t.heading),
              LvChipGroup<String>(
                options: names,
                selected: _paidBy,
                onChanged: (v) => setState(() => _paidBy = v ?? _paidBy),
              ),
              Text('Split between', style: t.heading),
              LvMultiChipGroup<String>(
                options: names,
                selected: _split,
                onChanged: (v) => setState(() => _split = {...v}),
              ),
              if (amount > 0 && _split.isNotEmpty)
                Text(
                  '${rupees(splitEqually(amount, _split.length).first)} each',
                  style: t.body.copyWith(color: t.textSecondary),
                ),
            ],
          ],
        );
      },
    );
  }
}

class _ChoreSheet extends StatefulWidget {
  final House house;

  const _ChoreSheet({required this.house});

  @override
  State<_ChoreSheet> createState() => _ChoreSheetState();
}

class _ChoreSheetState extends State<_ChoreSheet> {
  final _title = TextEditingController();

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: _title,
    builder:
        (context, title, _) => _Sheet(
          title: 'Add a chore',
          button: 'Add chore',
          onSave:
              title.text.trim().isEmpty
                  ? null
                  : () =>
                      HouseService.addChore(widget.house, title.text.trim()),
          children: [
            TextField(
              controller: _title,
              maxLength: 40,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Chore',
                hintText: 'Take out the trash',
                counterText: '',
              ),
            ),
          ],
        ),
  );
}
