import 'package:flutter_test/flutter_test.dart';
import 'package:buddy/models/house.dart';

void main() {
  const house = House(
    id: 'x',
    name: 'Flat',
    memberIds: ['a', 'b'],
    names: {'a': 'Asha', 'b': 'Bhavna', 'c': 'Chetan'},
    rentDay: 5,
    rentFrom: '2026-12',
    rentPaid: {
      '2026-12': {'a'},
    },
  );

  test('balances add up to zero and settling clears them', () {
    final bills = [
      const Expense(
        what: 'Power',
        amount: 1000,
        paidBy: 'a',
        split: ['a', 'b', 'c'],
      ),
      const Expense(what: 'WiFi', amount: 501, paidBy: 'b', split: ['a', 'b']),
      const Expense(what: 'Gas', amount: 90, paidBy: 'c', split: ['b']),
    ];
    final before = balances(bills);
    expect(before.values.fold(0, (a, b) => a + b), 0);
    final after = balances([
      ...bills,
      for (final p in settlements(before))
        Expense(
          what: '',
          amount: p.amount,
          paidBy: p.from,
          split: [p.to],
          settle: true,
        ),
    ]);
    expect(after.values.every((v) => v == 0), isTrue);
    expect(settlements(after), isEmpty);
  });

  test('rent counts down, goes late, and moves on once paid', () {
    expect(nextRent(house, 'b', DateTime(2026, 12, 2))!.days, 3);
    expect(nextRent(house, 'b', DateTime(2026, 12, 8))!.days, -3);
    final paid = nextRent(house, 'a', DateTime(2026, 12, 8))!;
    expect(paid.month, '2027-01');
    expect(paid.due, DateTime(2027, 1, 5));
  });

  test('a home set up after rent day is not late', () {
    final now = DateTime(2026, 12, 20);
    expect(rentStart(5, now), '2027-01');
    expect(rentStart(25, now), '2026-12');
    final fresh = House.fromMap('x', {
      'memberIds': ['a'],
      'rentDay': 5,
      'rentFrom': rentStart(5, now),
    });
    expect(nextRent(fresh, 'a', now)!.days, 16);
  });

  test('chore turns survive someone leaving', () {
    expect(const Chore(title: 'x', turn: 3).next(['a', 'b']), 'b');
    expect(const Chore(title: 'x').next([]), isNull);
  });
}
