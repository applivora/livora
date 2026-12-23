import 'package:flutter/material.dart';
import 'package:buddy/config/livora_tokens.dart';
import 'package:buddy/models/house.dart';
import 'package:buddy/models/listing_view.dart' show rupees;
import 'package:buddy/utils/date_helper.dart';
import 'package:buddy/widgets/listing/listing_photo.dart';
import 'package:buddy/widgets/livora/lv_button.dart';
import 'package:buddy/widgets/livora/lv_section.dart';

/// Shown until the person has a home.
class HouseInvite extends StatelessWidget {
  final Future<void> Function() onCreate;
  final Future<void> Function() onJoin;

  const HouseInvite({super.key, required this.onCreate, required this.onJoin});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return LvCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Run your home together', style: t.section),
          const SizedBox(height: LivoraTokens.space12),
          for (final (icon, text) in const [
            (Icons.event_outlined, 'Know when rent is due and who has paid'),
            (Icons.receipt_long_outlined, 'Split bills and see who owes whom'),
            (Icons.autorenew, 'Take turns on chores'),
          ])
            Padding(
              padding: const EdgeInsets.only(bottom: LivoraTokens.space8),
              child: Row(
                children: [
                  Icon(icon, size: 22, color: t.primaryText),
                  const SizedBox(width: LivoraTokens.space12),
                  Expanded(child: Text(text, style: t.body)),
                ],
              ),
            ),
          const SizedBox(height: LivoraTokens.space8),
          LvButton(label: 'Set up my home', onPressed: onCreate),
          const SizedBox(height: LivoraTokens.space8),
          LvButton(
            label: 'Join with a code',
            style: LvButtonStyle.secondary,
            onPressed: onJoin,
          ),
        ],
      ),
    );
  }
}

class HouseHeader extends StatelessWidget {
  final House house;
  final String me;
  final VoidCallback onInvite;
  final VoidCallback onEdit;
  final VoidCallback onLeave;

  const HouseHeader({
    super.key,
    required this.house,
    required this.me,
    required this.onInvite,
    required this.onEdit,
    required this.onLeave,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: Text(
                  house.name,
                  style: t.display,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Text(
                [
                  for (final m in house.memberIds) house.nameOf(m, me: me),
                ].join(', '),
                style: t.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
        const SizedBox(width: LivoraTokens.space8),
        LvRoundButton(
          icon: Icons.person_add_alt,
          label: 'Invite flatmates',
          onPressed: onInvite,
        ),
        PopupMenuButton<VoidCallback>(
          tooltip: 'Home options',
          icon: Icon(Icons.more_vert, color: t.textPrimary),
          onSelected: (action) => action(),
          itemBuilder:
              (_) => [
                PopupMenuItem(
                  value: onEdit,
                  child: const Text('Edit home and rent'),
                ),
                PopupMenuItem(value: onLeave, child: const Text('Leave home')),
              ],
        ),
      ],
    );
  }
}

class RentCard extends StatelessWidget {
  final House house;
  final String me;
  final DateTime now;
  final VoidCallback onSetUp;
  final void Function(String month, bool paid) onPaid;

  const RentCard({
    super.key,
    required this.house,
    required this.me,
    required this.now,
    required this.onSetUp,
    required this.onPaid,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final next = nextRent(house, me, now);
    if (next == null) {
      return LvTile(
        icon: Icons.event_outlined,
        title: 'Add your rent day',
        subtitle: 'See how many days are left and who has paid.',
        onTap: onSetUp,
      );
    }
    final thisMonth = monthKey(now);
    final iPaid = house.paid(thisMonth, me);
    final (headline, color) = switch (next.days) {
      < 0 => (
        'Rent is ${-next.days} ${next.days == -1 ? 'day' : 'days'} late',
        t.danger,
      ),
      0 => ('Rent is due today', t.danger),
      1 => ('Rent is due tomorrow', t.textPrimary),
      _ => ('Rent is due in ${next.days} days', t.textPrimary),
    };
    final amount = house.rentAmount;
    // Who paid for the month on the card
    final month = iPaid ? thisMonth : next.month;
    return LvCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(headline, style: t.section.copyWith(color: color)),
          Text(
            [
              MaterialLocalizations.of(context).formatMediumDate(next.due),
              if (amount != null) '${rupees(amount)} for the home',
            ].join(' · '),
            style: t.label,
          ),
          const SizedBox(height: LivoraTokens.space12),
          Wrap(
            spacing: LivoraTokens.space16,
            runSpacing: LivoraTokens.space8,
            children: [
              for (final uid in house.memberIds)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      house.paid(month, uid)
                          ? Icons.check_circle
                          : Icons.radio_button_unchecked,
                      size: 20,
                      color:
                          house.paid(month, uid) ? t.success : t.textSecondary,
                      semanticLabel:
                          house.paid(month, uid) ? 'Paid' : 'Not paid',
                    ),
                    const SizedBox(width: LivoraTokens.space4),
                    Text(house.nameOf(uid, me: me), style: t.body),
                  ],
                ),
            ],
          ),
          const SizedBox(height: LivoraTokens.space12),
          LvButton(
            label: iPaid ? "Undo: I haven't paid this month" : "I've paid",
            style: iPaid ? LvButtonStyle.text : LvButtonStyle.primary,
            onPressed: () async => onPaid(month, !iPaid),
          ),
        ],
      ),
    );
  }
}

class MoneyCard extends StatelessWidget {
  final House house;
  final String me;
  final List<Expense> expenses;
  final Future<void> Function() onAdd;
  final void Function(({String from, String to, int amount}) payment) onSettle;

  const MoneyCard({
    super.key,
    required this.house,
    required this.me,
    required this.expenses,
    required this.onAdd,
    required this.onSettle,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final sums = balances(expenses);
    final mine = sums[me] ?? 0;
    final payments = settlements(sums);
    return LvCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            mine == 0
                ? 'You are all settled'
                : mine > 0
                ? 'You get back ${rupees(mine)}'
                : 'You owe ${rupees(-mine)}',
            style: t.section.copyWith(
              color:
                  mine == 0
                      ? t.textPrimary
                      : mine > 0
                      ? t.success
                      : t.danger,
            ),
          ),
          if (expenses.isEmpty)
            Text('Add the first bill to start.', style: t.label),
          for (final p in payments)
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(rupees(p.amount), style: t.heading),
                      Text(
                        '${house.nameOf(p.from, me: me)} to '
                        '${house.nameOf(p.to, me: me).replaceAll('You', 'you')}',
                        style: t.label,
                      ),
                    ],
                  ),
                ),
                if (p.from == me || p.to == me)
                  TextButton(
                    onPressed: () => onSettle(p),
                    style: TextButton.styleFrom(
                      foregroundColor: t.primaryText,
                      minimumSize: const Size(0, LivoraTokens.minTouch),
                    ),
                    child: const Text('Settle'),
                  )
                else
                  const SizedBox(height: LivoraTokens.minTouch),
              ],
            ),
          const SizedBox(height: LivoraTokens.space12),
          LvButton(
            label: 'Add a bill',
            icon: Icons.add,
            style: LvButtonStyle.secondary,
            onPressed: onAdd,
          ),
        ],
      ),
    );
  }
}

class ExpenseRow extends StatelessWidget {
  final House house;
  final String me;
  final Expense expense;
  final VoidCallback? onDelete;

  const ExpenseRow({
    super.key,
    required this.house,
    required this.me,
    required this.expense,
    this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final e = expense;
    final who = house.nameOf(e.paidBy, me: me);
    final date = DateHelper.formatDate(e.at);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: LivoraTokens.space8),
      child: Row(
        children: [
          LvIconBox(
            e.settle ? Icons.handshake_outlined : Icons.receipt_long_outlined,
            color: e.settle ? t.success : t.primaryText,
            size: 40,
          ),
          const SizedBox(width: LivoraTokens.space12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  e.what,
                  style: t.body.copyWith(fontWeight: FontWeight.w600),
                ),
                Text(
                  [
                    e.settle
                        ? '$who paid ${e.split.map((u) => house.nameOf(u, me: me).replaceAll('You', 'you')).join(', ')}'
                        : '$who paid, split by ${e.split.length}',
                    if (date.isNotEmpty) date,
                  ].join(' · '),
                  style: t.label,
                ),
              ],
            ),
          ),
          const SizedBox(width: LivoraTokens.space8),
          Text(rupees(e.amount), style: t.heading),
          if (onDelete != null)
            IconButton(
              icon: const Icon(Icons.delete_outline),
              tooltip: 'Delete ${e.what}',
              color: t.textSecondary,
              onPressed: onDelete,
            ),
        ],
      ),
    );
  }
}

class ChoresCard extends StatelessWidget {
  final House house;
  final String me;
  final List<Chore> chores;
  final Future<void> Function() onAdd;
  final ValueChanged<Chore> onDone;
  final ValueChanged<Chore> onDelete;

  const ChoresCard({
    super.key,
    required this.house,
    required this.me,
    required this.chores,
    required this.onAdd,
    required this.onDone,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return LvCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (chores.isEmpty)
            Text(
              'Add dishes, trash or cleaning. Livora keeps track of whose turn it is.',
              style: t.body.copyWith(color: t.textSecondary),
            ),
          for (final c in chores) _row(context, c),
          const SizedBox(height: LivoraTokens.space12),
          LvButton(
            label: 'Add a chore',
            icon: Icons.add,
            style: LvButtonStyle.secondary,
            onPressed: onAdd,
          ),
        ],
      ),
    );
  }

  Widget _row(BuildContext context, Chore c) {
    final t = context.tokens;
    final next = c.next(house.memberIds);
    final name = next == null ? '' : house.nameOf(next, me: me);
    final last = DateHelper.formatDate(c.doneAt);
    return Row(
      children: [
        PersonAvatar(
          url: null,
          name: next == null ? '' : house.nameOf(next),
          size: 40,
        ),
        const SizedBox(width: LivoraTokens.space12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                c.title,
                style: t.body.copyWith(fontWeight: FontWeight.w600),
              ),
              Text(
                [
                  next == me ? 'Your turn' : "$name's turn",
                  if (last.isNotEmpty) 'done $last',
                ].join(' · '),
                style: t.label.copyWith(
                  color: next == me ? t.primaryText : t.textSecondary,
                ),
              ),
            ],
          ),
        ),
        TextButton(
          onPressed: () => onDone(c),
          style: TextButton.styleFrom(
            foregroundColor: t.primaryText,
            minimumSize: const Size(0, LivoraTokens.minTouch),
          ),
          child: Text('Done', semanticsLabel: '${c.title} done'),
        ),
        IconButton(
          icon: const Icon(Icons.close, size: 20),
          tooltip: 'Remove ${c.title}',
          color: t.textSecondary,
          onPressed: () => onDelete(c),
        ),
      ],
    );
  }
}
