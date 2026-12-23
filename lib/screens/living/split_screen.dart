import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:buddy/config/livora_tokens.dart';
import 'package:buddy/models/living.dart';
import 'package:buddy/widgets/livora/lv_button.dart';
import 'package:buddy/widgets/livora/lv_chip_group.dart';
import 'package:buddy/widgets/livora/lv_money_field.dart';

class _Person {
  final name = TextEditingController();
  final amount = TextEditingController();

  void dispose() {
    name.dispose();
    amount.dispose();
  }
}

/// Bill splitter. Nothing leaves the phone unless the user shares it.
class SplitScreen extends StatefulWidget {
  const SplitScreen({super.key});

  @override
  State<SplitScreen> createState() => _SplitScreenState();
}

class _SplitScreenState extends State<SplitScreen> {
  static const _maxPeople = 12;

  final _what = TextEditingController();
  final _total = TextEditingController();
  final _people = [_Person(), _Person()];
  bool _custom = false;

  @override
  void dispose() {
    _what.dispose();
    _total.dispose();
    for (final p in _people) {
      p.dispose();
    }
    super.dispose();
  }

  int get _sum => parseMoney(_total.text) ?? 0;

  List<int> get _shares =>
      _custom
          ? [for (final p in _people) parseMoney(p.amount.text) ?? 0]
          : splitEqually(_sum, _people.length);

  int get _left => _sum - _shares.fold(0, (a, b) => a + b);

  String _nameOf(int i) {
    final name = _people[i].name.text.trim();
    return name.isEmpty ? 'Person ${i + 1}' : name;
  }

  Future<void> _share() async {
    final shares = _shares;
    final what = _what.text.trim();
    await Share.share(
      [
        '${what.isEmpty ? 'Bill' : what}: ₹${formatIndian(_sum)}',
        for (var i = 0; i < shares.length; i++)
          '${_nameOf(i)}: ₹${formatIndian(shares[i])}',
      ].join('\n'),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Scaffold(
      backgroundColor: t.bg,
      appBar: AppBar(
        backgroundColor: t.bg,
        foregroundColor: t.textPrimary,
        title: Text('Split it', style: t.heading),
      ),
      body: ListenableBuilder(
        listenable: Listenable.merge([
          _total,
          for (final p in _people) p.amount,
        ]),
        builder: (context, _) {
          final shares = _shares;
          final left = _left;
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: ListView(
                padding: const EdgeInsets.all(LivoraTokens.space16),
                children: [
                  TextField(
                    controller: _what,
                    maxLength: 40,
                    style: t.body,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      labelText: 'What for? (optional)',
                      counterText: '',
                    ),
                  ),
                  const SizedBox(height: LivoraTokens.space12),
                  LvMoneyField(controller: _total, label: 'Total'),
                  const SizedBox(height: LivoraTokens.space16),
                  LvChipGroup<bool>(
                    options: const {false: 'Equal', true: 'Custom'},
                    selected: _custom,
                    onChanged: (v) => setState(() => _custom = v ?? _custom),
                  ),
                  const SizedBox(height: LivoraTokens.space16),
                  for (final (i, person) in _people.indexed)
                    Padding(
                      padding: const EdgeInsets.only(
                        bottom: LivoraTokens.space12,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            flex: 3,
                            child: TextField(
                              controller: person.name,
                              maxLength: 24,
                              style: t.body,
                              textCapitalization: TextCapitalization.words,
                              decoration: InputDecoration(
                                labelText: 'Person ${i + 1}',
                                counterText: '',
                              ),
                            ),
                          ),
                          const SizedBox(width: LivoraTokens.space12),
                          Expanded(
                            flex: 2,
                            child:
                                _custom
                                    ? LvMoneyField(
                                      controller: person.amount,
                                      label: 'Share',
                                    )
                                    : Text(
                                      '₹${formatIndian(shares[i])}',
                                      style: t.heading,
                                      textAlign: TextAlign.end,
                                    ),
                          ),
                          if (_people.length > 2)
                            IconButton(
                              icon: const Icon(Icons.close),
                              tooltip: 'Remove ${_nameOf(i)}',
                              color: t.textSecondary,
                              onPressed: () {
                                setState(() => _people.remove(person));
                                // The fields still use it during this frame
                                WidgetsBinding.instance.addPostFrameCallback(
                                  (_) => person.dispose(),
                                );
                              },
                            ),
                        ],
                      ),
                    ),
                  if (_people.length < _maxPeople)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        icon: const Icon(Icons.add),
                        label: const Text('Add person'),
                        style: TextButton.styleFrom(
                          foregroundColor: t.primaryText,
                        ),
                        onPressed: () => setState(() => _people.add(_Person())),
                      ),
                    ),
                  if (_custom && _sum > 0 && left != 0)
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        left > 0
                            ? '₹${formatIndian(left)} left to share out'
                            : '₹${formatIndian(-left)} over the total',
                        style: t.body.copyWith(color: t.danger),
                      ),
                    ),
                  const SizedBox(height: LivoraTokens.space16),
                  LvButton(
                    label: 'Share',
                    onPressed: _sum > 0 && left == 0 ? _share : null,
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
