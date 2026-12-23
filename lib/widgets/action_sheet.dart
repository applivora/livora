import 'package:flutter/material.dart';
import 'package:buddy/config/livora_tokens.dart';
import 'package:buddy/widgets/list_hostel_form.dart';
import 'package:buddy/widgets/list_room_form.dart';
import 'package:buddy/widgets/list_service_form.dart';
import 'package:buddy/widgets/livora/lv_option_card.dart';
import 'package:buddy/widgets/room_request_form.dart';

/// Asks what to post, then opens that form.
Future<void> showPostSheet(BuildContext context) async {
  final form = await showModalBottomSheet<Widget>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    backgroundColor: context.tokens.bg,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(LivoraTokens.radiusSheet),
      ),
    ),
    builder: (context) {
      Widget option(String emoji, String label, String helper, Widget form) =>
          LvOptionCard(
            emoji: emoji,
            label: label,
            helper: helper,
            selected: false,
            onTap: () => Navigator.pop(context, form),
          );
      return SingleChildScrollView(
        padding: const EdgeInsets.all(LivoraTokens.space16),
        child: SafeArea(
          top: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Semantics(
                header: true,
                child: Text('Post something', style: context.tokens.title),
              ),
              const SizedBox(height: LivoraTokens.space12),
              option(
                '🏠',
                'I have a room',
                'Find someone for it',
                const ListRoomForm(),
              ),
              option(
                '🧑‍🤝‍🧑',
                'I need a flatmate',
                'Say where, and your budget',
                const RoomRequestForm(),
              ),
              option(
                '🏢',
                'I run a PG or hostel',
                'List rooms and prices',
                const ListHostelForm(),
              ),
              option(
                '🧺',
                'I offer a service',
                'Mess, laundry, library and more',
                const ListServiceForm(),
              ),
            ],
          ),
        ),
      );
    },
  );
  if (form == null || !context.mounted) return;
  await Navigator.push(context, MaterialPageRoute(builder: (_) => form));
}
