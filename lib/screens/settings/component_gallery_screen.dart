import 'package:flutter/material.dart';
import 'package:buddy/config/livora_tokens.dart';
import 'package:buddy/widgets/livora/lv_button.dart';
import 'package:buddy/widgets/livora/lv_chip_group.dart';
import 'package:buddy/widgets/livora/lv_empty_state.dart';
import 'package:buddy/widgets/livora/lv_money_field.dart';
import 'package:buddy/widgets/livora/lv_option_card.dart';
import 'package:buddy/widgets/livora/lv_skeleton.dart';

/// Debug-only page showing every shared component.
class ComponentGalleryScreen extends StatefulWidget {
  const ComponentGalleryScreen({super.key});

  @override
  State<ComponentGalleryScreen> createState() => _ComponentGalleryScreenState();
}

class _ComponentGalleryScreenState extends State<ComponentGalleryScreen> {
  final _money = TextEditingController();
  String? _chip = 'now';
  bool _card = true;

  @override
  void dispose() {
    _money.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: LivoraTokens.space16);
    return Scaffold(
      appBar: AppBar(title: const Text('Components')),
      body: ListView(
        padding: const EdgeInsets.all(LivoraTokens.space16),
        children: [
          LvButton(
            label: 'Primary',
            onPressed: () => Future.delayed(const Duration(seconds: 1)),
          ),
          gap,
          LvButton(
            label: 'Secondary',
            style: LvButtonStyle.secondary,
            onPressed: () async {},
          ),
          LvButton(
            label: 'Text',
            style: LvButtonStyle.text,
            onPressed: () async {},
          ),
          gap,
          LvOptionCard(
            emoji: '🛏️',
            label: 'Option card',
            helper: 'With helper text',
            selected: _card,
            onTap: () => setState(() => _card = !_card),
          ),
          LvChipGroup<String>(
            options: const {'now': 'Right now', 'later': 'Later'},
            selected: _chip,
            onChanged: (v) => setState(() => _chip = v),
          ),
          gap,
          LvMoneyField(controller: _money, label: 'Budget'),
          gap,
          const LvSkeleton(height: 48),
          const LvEmptyState(
            emoji: '🔍',
            title: 'Nothing here',
            message: 'Try a different search.',
          ),
        ],
      ),
    );
  }
}
