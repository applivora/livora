import 'package:flutter/material.dart';
import 'package:buddy/config/livora_tokens.dart';
import 'package:buddy/models/living.dart';
import 'package:buddy/services/living_service.dart';
import 'package:buddy/widgets/livora/lv_section.dart';

/// Things to sort out before and just after moving in.
class ChecklistScreen extends StatefulWidget {
  final String? persona;

  const ChecklistScreen({super.key, required this.persona});

  @override
  State<ChecklistScreen> createState() => _ChecklistScreenState();
}

class _ChecklistScreenState extends State<ChecklistScreen> {
  late final _stream = LivingService.checklist();

  Future<void> _save(Future<void> Function() change) async {
    try {
      await change();
    } catch (e) {
      debugPrint('Could not save checklist: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not save. Try again.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final items = checklistFor(widget.persona);
    return Scaffold(
      backgroundColor: t.bg,
      appBar: AppBar(title: const Text('Move-in checklist')),
      body: StreamBuilder(
        stream: _stream,
        builder: (context, snapshot) {
          final state = snapshot.data ?? const ChecklistState();
          final done = state.doneOf(items);
          return ListView(
            padding: const EdgeInsets.all(LivoraTokens.space16),
            children: [
              Text(
                done == items.length
                    ? 'All done. Enjoy the new place.'
                    : '$done of ${items.length} done',
                style: t.section,
              ),
              const SizedBox(height: LivoraTokens.space12),
              LinearProgressIndicator(
                value: done / items.length,
                minHeight: 8,
                borderRadius: BorderRadius.circular(LivoraTokens.radiusPill),
                color: t.success,
                backgroundColor: t.border,
                semanticsLabel: 'Checklist progress',
              ),
              const SizedBox(height: LivoraTokens.space16),
              LvCard(
                child: Column(
                  children: [
                    for (final item in items)
                      CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        controlAffinity: ListTileControlAffinity.leading,
                        activeColor: t.primaryFill,
                        title: Text(item.label, style: t.body),
                        value: state.done.contains(item.id),
                        onChanged:
                            (on) => _save(
                              () => LivingService.tick(item.id, on == true),
                            ),
                      ),
                  ],
                ),
              ),
              if (!state.finished(items))
                TextButton(
                  onPressed: () => _save(LivingService.dismissChecklist),
                  child: const Text("Don't remind me on Home"),
                ),
            ],
          );
        },
      ),
    );
  }
}
