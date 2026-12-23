import 'package:buddy/config/theme.dart';
import 'package:buddy/widgets/livora/lv_button.dart';
import 'package:buddy/widgets/livora/lv_chip_group.dart';
import 'package:buddy/widgets/livora/lv_empty_state.dart';
import 'package:buddy/widgets/livora/lv_money_field.dart';
import 'package:buddy/widgets/livora/lv_option_card.dart';
import 'package:buddy/widgets/livora/lv_step_scaffold.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// A small phone at 1.3x text size.
Widget app(Widget child) => MaterialApp(
  theme: BuddyTheme.darkTheme,
  builder:
      (context, c) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: const TextScaler.linear(1.3)),
        child: c!,
      ),
  home: child,
);

void main() {
  testWidgets('components fit a small phone at 1.3x text', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final money = TextEditingController();

    await tester.pumpWidget(
      app(
        LvStepScaffold(
          title: 'A fairly long question title that wraps',
          subtitle: 'With a subtitle underneath',
          progress: 0.5,
          onBack: () {},
          actions: [LvButton(label: 'Continue', onPressed: () async {})],
          children: [
            LvOptionCard(
              emoji: '🧑‍🤝‍🧑',
              label: 'I need a flatmate to share my place',
              helper: 'Helper text that is long enough to wrap onto a line',
              selected: true,
              onTap: () {},
            ),
            LvChipGroup<int>(
              options: const {1: 'Right now', 2: 'This month', 3: 'Later'},
              selected: 1,
              onChanged: (_) {},
            ),
            LvMoneyField(controller: money, label: 'Budget'),
            const LvEmptyState(emoji: '🔍', title: 'Empty', message: 'None'),
          ],
        ),
      ),
    );

    expect(tester.takeException(), isNull);
  });

  testWidgets('button ignores a second tap while busy', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      app(
        Scaffold(
          body: LvButton(
            label: 'Save',
            onPressed: () async {
              taps++;
              await Future<void>.delayed(const Duration(seconds: 1));
            },
          ),
        ),
      ),
    );

    await tester.tap(find.byType(FilledButton));
    await tester.pump();
    await tester.tap(find.byType(FilledButton), warnIfMissed: false);
    await tester.pump(const Duration(seconds: 2));

    expect(taps, 1);
  });

  test('money is grouped the Indian way', () {
    expect(formatIndian(999), '999');
    expect(formatIndian(10000), '10,000');
    expect(formatIndian(100000), '1,00,000');
    expect(formatIndian(12345678), '1,23,45,678');
    expect(parseMoney('1,00,000'), 100000);
  });
}
