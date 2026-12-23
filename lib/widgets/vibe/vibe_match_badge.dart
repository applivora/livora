import 'package:flutter/material.dart';
import 'package:buddy/config/livora_tokens.dart';
import 'package:buddy/screens/vibe/vibe_check_screen.dart';
import 'package:buddy/services/vibe_match_service.dart';
import 'package:buddy/services/vibe_profile_service.dart';
import 'package:buddy/widgets/livora/lv_section.dart';

/// Match score and, unless [compact], why.
class VibeMatchBadge extends StatelessWidget {
  final VibeProfile mine;
  final VibeProfile theirs;
  final bool compact;

  const VibeMatchBadge({
    super.key,
    required this.mine,
    required this.theirs,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final score = vibeScore(mine, theirs);
    if (score == null) {
      return compact
          ? const SizedBox.shrink()
          : Text('Not enough answers yet', style: t.label);
    }
    final headline = Text(
      compact ? '$score% match' : '$score% · ${vibeLabel(score)}',
      style: (compact ? t.label : t.heading).copyWith(
        color: t.vibe,
        fontWeight: FontWeight.w600,
      ),
    );
    if (compact) return headline;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        headline,
        Text(vibeReasons(mine, theirs).join(' · '), style: t.label),
      ],
    );
  }
}

/// Invitation for users without a vibe.
class VibeInvite extends StatelessWidget {
  const VibeInvite({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: LivoraTokens.space8),
      child: LvTile(
        icon: Icons.auto_awesome_outlined,
        color: context.tokens.vibe,
        title: 'Take the Vibe Check',
        subtitle: 'One minute, then see your match.',
        onTap:
            () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const VibeCheckScreen()),
            ),
      ),
    );
  }
}

/// The badge for one person, or the invitation, loaded on demand.
class VibeMatchSection extends StatelessWidget {
  final String otherUid;

  const VibeMatchSection({super.key, required this.otherUid});

  Future<(VibeProfile?, VibeProfile?)> _load() async {
    final service = VibeProfileService();
    final mine = await service.mine();
    final theirs = (await service.fetchMany([otherUid]))[otherUid];
    return (mine, theirs);
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: VibeProfileService().changes,
    builder:
        (context, _, __) => FutureBuilder(
          future: _load(),
          builder: (context, snapshot) {
            final data = snapshot.data;
            if (data == null) return const SizedBox.shrink();
            final (mine, theirs) = data;
            if (mine == null) return const VibeInvite();
            if (theirs == null) return const SizedBox.shrink();
            return LvCard(child: VibeMatchBadge(mine: mine, theirs: theirs));
          },
        ),
  );
}
