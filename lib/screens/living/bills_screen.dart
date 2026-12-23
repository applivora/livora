import 'package:flutter/material.dart';
import 'package:buddy/config/livora_tokens.dart';
import 'package:buddy/models/house.dart';
import 'package:buddy/services/house_service.dart';
import 'package:buddy/widgets/living/house_cards.dart';
import 'package:buddy/widgets/livora/lv_empty_state.dart';

/// Every bill and settlement of a home.
class BillsScreen extends StatefulWidget {
  final House house;
  final String me;

  const BillsScreen({super.key, required this.house, required this.me});

  @override
  State<BillsScreen> createState() => _BillsScreenState();
}

class _BillsScreenState extends State<BillsScreen> {
  late final _bills = HouseService.expenses(widget.house);

  Future<void> _delete(Expense e) async {
    final sure = await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: Text('Delete "${e.what}"?'),
            content: const Text('Balances change for everyone in the home.'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Keep'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Delete'),
              ),
            ],
          ),
    );
    if (sure != true) return;
    try {
      await HouseService.deleteExpense(widget.house, e);
    } catch (error) {
      debugPrint('Could not delete bill: $error');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not delete. Try again.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Scaffold(
      backgroundColor: t.bg,
      appBar: AppBar(title: const Text('All bills')),
      body: StreamBuilder(
        stream: _bills,
        builder: (context, snapshot) {
          final bills = snapshot.data;
          if (bills == null) {
            return snapshot.hasError
                ? const LvEmptyState(
                  icon: Icons.wifi_off_outlined,
                  title: "Couldn't load bills",
                  message: 'Check your connection and open this again.',
                )
                : const Center(child: CircularProgressIndicator());
          }
          if (bills.isEmpty) {
            return const LvEmptyState(
              icon: Icons.receipt_long_outlined,
              title: 'No bills yet',
              message: 'Bills you add in the Living tab show here.',
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(LivoraTokens.space16),
            itemCount: bills.length,
            separatorBuilder: (_, __) => Divider(height: 1, color: t.border),
            itemBuilder: (context, i) {
              final e = bills[i];
              final mine = e.addedBy == widget.me || e.paidBy == widget.me;
              return ExpenseRow(
                house: widget.house,
                me: widget.me,
                expense: e,
                onDelete: mine ? () => _delete(e) : null,
              );
            },
          );
        },
      ),
    );
  }
}
