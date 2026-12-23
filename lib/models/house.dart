/// A shared home in the Living tab: rent, expenses and chores.
library;

import 'package:buddy/models/listing_view.dart' show asDate, asNumber;
import 'package:buddy/models/living.dart' show splitEqually;

class House {
  /// Also the invite code.
  final String id;
  final String name;
  final List<String> memberIds;

  /// Includes people who moved out, so old expenses keep a name.
  final Map<String, String> names;
  final int? rentAmount;
  final int? rentDay;

  /// First month to track, such as 2026-12.
  final String rentFrom;

  /// Month to the members who paid.
  final Map<String, Set<String>> rentPaid;

  const House({
    required this.id,
    required this.name,
    required this.memberIds,
    required this.names,
    this.rentAmount,
    this.rentDay,
    this.rentFrom = '',
    this.rentPaid = const {},
  });

  factory House.fromMap(String id, Map<String, dynamic> d) {
    final names = d['names'];
    final paid = d['rentPaid'];
    return House(
      id: id,
      name: '${d['name'] ?? 'Home'}',
      memberIds: [
        if (d['memberIds'] is List)
          for (final m in d['memberIds'] as List) '$m',
      ],
      names: {
        if (names is Map)
          for (final e in names.entries) '${e.key}': '${e.value}',
      },
      rentAmount: asNumber(d['rentAmount'])?.toInt(),
      rentDay: asNumber(d['rentDay'])?.toInt(),
      rentFrom: '${d['rentFrom'] ?? ''}',
      rentPaid: {
        if (paid is Map)
          for (final e in paid.entries)
            if (e.value is List)
              '${e.key}': {for (final uid in e.value as List) '$uid'},
      },
    );
  }

  String nameOf(String uid, {String? me}) =>
      uid == me ? 'You' : names[uid] ?? 'Flatmate';

  bool paid(String month, String uid) =>
      rentPaid[month]?.contains(uid) ?? false;
}

String monthKey(DateTime d) => '${d.year}-${'${d.month}'.padLeft(2, '0')}';

/// First month to track when rent is set up on [now].
String rentStart(int day, DateTime now) =>
    monthKey(now.day > day ? DateTime(now.year, now.month + 1) : now);

/// The rent [uid] should think about next. Days are negative when late.
({String month, DateTime due, int days})? nextRent(
  House house,
  String uid,
  DateTime now,
) {
  final day = house.rentDay;
  if (day == null) return null;
  var month = DateTime(now.year, now.month);
  while (monthKey(month).compareTo(house.rentFrom) < 0) {
    month = DateTime(month.year, month.month + 1);
  }
  if (house.paid(monthKey(month), uid)) {
    month = DateTime(month.year, month.month + 1);
  }
  final due = DateTime(month.year, month.month, day);
  // Whole days in UTC, so a clock change cannot lose one
  final days =
      DateTime.utc(
        due.year,
        due.month,
        due.day,
      ).difference(DateTime.utc(now.year, now.month, now.day)).inDays;
  return (month: monthKey(month), due: due, days: days);
}

class Expense {
  final String id;
  final String what;
  final int amount;
  final String paidBy;
  final List<String> split;

  /// Money handed back, not something bought.
  final bool settle;
  final String addedBy;
  final DateTime? at;

  const Expense({
    this.id = '',
    required this.what,
    required this.amount,
    required this.paidBy,
    required this.split,
    this.settle = false,
    this.addedBy = '',
    this.at,
  });

  factory Expense.fromMap(String id, Map<String, dynamic> d) => Expense(
    id: id,
    what: '${d['what'] ?? ''}',
    amount: asNumber(d['amount'])?.toInt() ?? 0,
    paidBy: '${d['paidBy'] ?? ''}',
    split: [
      if (d['split'] is List)
        for (final uid in d['split'] as List) '$uid',
    ],
    settle: d['settle'] == true,
    addedBy: '${d['addedBy'] ?? ''}',
    at: asDate(d['at']),
  );

  Map<String, dynamic> toMap() => {
    'what': what,
    'amount': amount,
    'paidBy': paidBy,
    'split': split,
    'settle': settle,
    'addedBy': addedBy,
  };
}

/// What each person is owed. Negative means they owe. Always adds up to zero.
Map<String, int> balances(Iterable<Expense> expenses) {
  final sums = <String, int>{};
  for (final e in expenses) {
    if (e.split.isEmpty) continue;
    sums[e.paidBy] = (sums[e.paidBy] ?? 0) + e.amount;
    final shares = splitEqually(e.amount, e.split.length);
    for (final (i, uid) in e.split.indexed) {
      sums[uid] = (sums[uid] ?? 0) - shares[i];
    }
  }
  return sums;
}

/// Few payments that bring every balance to zero.
List<({String from, String to, int amount})> settlements(
  Map<String, int> balances,
) {
  final owes = [
    for (final e in balances.entries)
      if (e.value < 0) (e.key, -e.value),
  ]..sort((a, b) => b.$2.compareTo(a.$2));
  final owed = [
    for (final e in balances.entries)
      if (e.value > 0) (e.key, e.value),
  ]..sort((a, b) => b.$2.compareTo(a.$2));
  final result = <({String from, String to, int amount})>[];
  var i = 0, j = 0;
  while (i < owes.length && j < owed.length) {
    final amount = owes[i].$2 < owed[j].$2 ? owes[i].$2 : owed[j].$2;
    result.add((from: owes[i].$1, to: owed[j].$1, amount: amount));
    owes[i] = (owes[i].$1, owes[i].$2 - amount);
    owed[j] = (owed[j].$1, owed[j].$2 - amount);
    if (owes[i].$2 == 0) i++;
    if (owed[j].$2 == 0) j++;
  }
  return result;
}

class Chore {
  final String id;
  final String title;
  final int turn;
  final DateTime? doneAt;
  final String doneBy;

  const Chore({
    this.id = '',
    required this.title,
    this.turn = 0,
    this.doneAt,
    this.doneBy = '',
  });

  factory Chore.fromMap(String id, Map<String, dynamic> d) => Chore(
    id: id,
    title: '${d['title'] ?? ''}',
    turn: asNumber(d['turn'])?.toInt() ?? 0,
    doneAt: asDate(d['doneAt']),
    doneBy: '${d['doneBy'] ?? ''}',
  );

  /// Whose turn it is.
  String? next(List<String> members) =>
      members.isEmpty ? null : members[turn % members.length];
}
