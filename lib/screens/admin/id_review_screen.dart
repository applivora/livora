import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:buddy/config/livora_tokens.dart';
import 'package:buddy/services/verification_service.dart';
import 'package:buddy/widgets/livora/lv_button.dart';

/// Admin queue for ID documents, checked by hand until DigiLocker is added.
class IdReviewScreen extends StatelessWidget {
  const IdReviewScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('ID checks')),
    body: StreamBuilder(
      stream: VerificationService().pendingIdReviews(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Center(child: Text('Could not load ID checks'));
        }
        final docs = snapshot.data?.docs;
        if (docs == null) {
          return const Center(child: CircularProgressIndicator());
        }
        if (docs.isEmpty) {
          return const Center(child: Text('Nothing waiting for review'));
        }
        return ListView.builder(
          itemCount: docs.length,
          itemBuilder: (context, index) {
            final name = '${docs[index].data()['username'] ?? 'No name'}';
            return ListTile(
              title: Text(name),
              subtitle: const Text('Tap to check'),
              trailing: const Icon(Icons.chevron_right),
              onTap:
                  () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => _ReviewPage(docs[index].id, name),
                    ),
                  ),
            );
          },
        );
      },
    ),
  );
}

class _ReviewPage extends StatefulWidget {
  final String uid;
  final String name;

  const _ReviewPage(this.uid, this.name);

  @override
  State<_ReviewPage> createState() => _ReviewPageState();
}

class _ReviewPageState extends State<_ReviewPage> {
  static const _reasons = [
    'Photo is blurry or cut off',
    'Name does not match the profile',
    'Document has expired',
    'Not an accepted document',
  ];

  late final _submission = VerificationService().idSubmission(widget.uid);

  Future<void> _decide({String? rejectReason}) async {
    try {
      await VerificationService().reviewId(
        widget.uid,
        rejectReason: rejectReason,
      );
      if (mounted) Navigator.pop(context);
    } catch (e) {
      debugPrint('ID review failed: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not save. Try again.')),
      );
    }
  }

  Future<void> _reject() async {
    final reason = await showDialog<String>(
      context: context,
      builder:
          (context) => SimpleDialog(
            title: const Text('Why is it not accepted?'),
            children: [
              for (final reason in _reasons)
                SimpleDialogOption(
                  onPressed: () => Navigator.pop(context, reason),
                  child: Text(reason),
                ),
            ],
          ),
    );
    if (reason != null) await _decide(rejectReason: reason);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Scaffold(
      appBar: AppBar(title: Text(widget.name)),
      body: FutureBuilder(
        future: _submission,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          final data = snapshot.data;
          final url = data?['documentUrl'];
          final at = data?['submittedAt'];
          return ListView(
            padding: const EdgeInsets.all(LivoraTokens.space16),
            children: [
              Text('${data?['idType'] ?? 'Unknown document'}', style: t.title),
              if (at is Timestamp)
                Text(
                  'Sent ${MaterialLocalizations.of(context).formatMediumDate(at.toDate())}',
                  style: t.label,
                ),
              const SizedBox(height: LivoraTokens.space16),
              if (url is String)
                InteractiveViewer(
                  maxScale: 6,
                  child: Image.network(
                    url,
                    semanticLabel: 'ID document',
                    loadingBuilder:
                        (_, child, progress) =>
                            progress == null
                                ? child
                                : const SizedBox(
                                  height: 240,
                                  child: Center(
                                    child: CircularProgressIndicator(),
                                  ),
                                ),
                    errorBuilder:
                        (_, _, _) =>
                            Text('Could not open the photo', style: t.body),
                  ),
                )
              else
                Text('No photo found', style: t.body),
              const SizedBox(height: LivoraTokens.space24),
              LvButton(
                label: 'Approve',
                onPressed: url is String ? _decide : null,
              ),
              const SizedBox(height: LivoraTokens.space8),
              LvButton(
                label: 'Not accepted',
                style: LvButtonStyle.secondary,
                onPressed: _reject,
              ),
            ],
          );
        },
      ),
    );
  }
}
