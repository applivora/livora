import 'package:flutter/material.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:buddy/services/server.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:buddy/screens/admin/id_review_screen.dart';

/// Simple admin moderation screen
class ModerationScreen extends StatefulWidget {
  const ModerationScreen({Key? key}) : super(key: key);

  @override
  State<ModerationScreen> createState() => _ModerationScreenState();
}

class _ModerationScreenState extends State<ModerationScreen> {
  String _selectedTab = 'pending';
  bool _isLoading = false;
  List<Map<String, dynamic>> _reports = [];

  @override
  void initState() {
    super.initState();
    _loadReports();
  }

  Future<void> _loadReports() async {
    setState(() => _isLoading = true);

    try {
      final result = await callServer<Map<String, dynamic>>('getReports', {
        'status': _selectedTab,
        'limit': 50,
      });

      setState(() {
        _reports = List<Map<String, dynamic>>.from(result.data['reports']);
        _isLoading = false;
      });
    } catch (e) {
      setState(() => _isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error loading reports: $e')));
      }
    }
  }

  Future<void> _updateReportStatus(String reportId, String status) async {
    try {
      await FirebaseFirestore.instance
          .collection('reports')
          .doc(reportId)
          .update({
            'status': status,
            'reviewedAt': FieldValue.serverTimestamp(),
          });

      _loadReports();

      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Report marked as $status')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error updating report: $e')));
      }
    }
  }

  /// Runs an admin action on the server, then closes the report.
  Future<void> _act(
    String reportId,
    String function,
    Map<String, dynamic> data,
  ) async {
    try {
      await callServer<void>(function, data);
    } on FirebaseFunctionsException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(e.message ?? 'That did not work')));
      return;
    }
    await _updateReportStatus(reportId, 'resolved');
  }

  Future<bool> _confirmSuspend() async =>
      await showDialog<bool>(
        context: context,
        builder:
            (context) => AlertDialog(
              title: const Text('Suspend this account?'),
              content: const Text(
                'They cannot post, pay or send messages, and their live listings are hidden.',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('Cancel'),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: const Text('Suspend'),
                ),
              ],
            ),
      ) ??
      false;

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(length: 3, child: _buildScaffold(context));
  }

  Widget _buildScaffold(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Moderation Dashboard'),
        actions: [
          IconButton(
            tooltip: 'ID checks',
            icon: const Icon(Icons.badge_outlined),
            onPressed:
                () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const IdReviewScreen()),
                ),
          ),
        ],
        bottom: TabBar(
          tabs: const [
            Tab(text: 'Pending'),
            Tab(text: 'Reviewed'),
            Tab(text: 'Resolved'),
          ],
          onTap: (index) {
            final statuses = ['pending', 'reviewed', 'resolved'];
            setState(() => _selectedTab = statuses[index]);
            _loadReports();
          },
        ),
      ),
      body:
          _isLoading
              ? const Center(child: CircularProgressIndicator())
              : _reports.isEmpty
              ? Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.check_circle, size: 64, color: Colors.grey[400]),
                    const SizedBox(height: 16),
                    Text(
                      'No $_selectedTab reports',
                      style: TextStyle(fontSize: 18, color: Colors.grey[600]),
                    ),
                  ],
                ),
              )
              : RefreshIndicator(
                onRefresh: _loadReports,
                child: ListView.builder(
                  itemCount: _reports.length,
                  itemBuilder: (context, index) {
                    final report = _reports[index];
                    return _buildReportCard(report);
                  },
                ),
              ),
    );
  }

  Widget _buildReportCard(Map<String, dynamic> report) {
    final reason = report['reason'] ?? 'unknown';
    final description = report['description'] ?? '';
    final createdAt = report['createdAt'] ?? '';
    final itemId = report['itemId'] ?? '';
    final reportId = report['id'] ?? '';

    return Card(
      margin: const EdgeInsets.all(8),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _getReasonIcon(reason),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _getReasonLabel(reason),
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                _getStatusChip(report['status'] ?? 'pending'),
              ],
            ),
            const SizedBox(height: 8),
            if (description.isNotEmpty) ...[
              Text(description, style: const TextStyle(fontSize: 14)),
              const SizedBox(height: 8),
            ],
            Text(
              'Item ID: $itemId',
              style: TextStyle(fontSize: 12, color: Colors.grey[600]),
            ),
            Text(
              'Reported: $createdAt',
              style: TextStyle(fontSize: 12, color: Colors.grey[600]),
            ),
            if (_selectedTab == 'resolved' &&
                const ['listing', 'user'].contains(report['itemType']))
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed:
                      () =>
                          report['itemType'] == 'listing'
                              ? _act(reportId, 'moderateListing', {
                                'listingId': itemId,
                                'action': 'restore',
                              })
                              : _act(reportId, 'setUserSuspended', {
                                'userId': itemId,
                                'suspended': false,
                              }),
                  icon: const Icon(Icons.undo),
                  label: Text(
                    report['itemType'] == 'listing'
                        ? 'Show listing again'
                        : 'Lift suspension',
                  ),
                ),
              ),
            if (_selectedTab == 'pending') ...[
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton.icon(
                    onPressed: () => _updateReportStatus(reportId, 'resolved'),
                    icon: const Icon(Icons.check),
                    label: const Text('Resolve'),
                  ),
                  const SizedBox(width: 8),
                  if (report['itemType'] == 'listing')
                    _dangerButton(
                      icon: Icons.visibility_off,
                      label: 'Hide listing',
                      onPressed:
                          () => _act(reportId, 'moderateListing', {
                            'listingId': itemId,
                            'action': 'hide',
                            'reason': reason,
                          }),
                    ),
                  if (report['itemType'] == 'user')
                    _dangerButton(
                      icon: Icons.block,
                      label: 'Suspend user',
                      onPressed: () async {
                        if (!await _confirmSuspend()) return;
                        await _act(reportId, 'setUserSuspended', {
                          'userId': itemId,
                          'suspended': true,
                          'reason': reason,
                        });
                      },
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _dangerButton({
    required IconData icon,
    required String label,
    required VoidCallback onPressed,
  }) => ElevatedButton.icon(
    onPressed: onPressed,
    icon: Icon(icon),
    label: Text(label),
    style: ElevatedButton.styleFrom(
      backgroundColor: Colors.red,
      foregroundColor: Colors.white,
    ),
  );

  Icon _getReasonIcon(String reason) {
    switch (reason) {
      case 'spam':
        return const Icon(Icons.report, color: Colors.orange);
      case 'inappropriate':
        return const Icon(Icons.warning, color: Colors.red);
      case 'scam':
        return const Icon(Icons.privacy_tip, color: Colors.deepOrange);
      case 'harassment':
        return const Icon(Icons.block, color: Colors.red);
      default:
        return const Icon(Icons.info, color: Colors.blue);
    }
  }

  String _getReasonLabel(String reason) {
    switch (reason) {
      case 'spam':
        return 'Spam or misleading';
      case 'inappropriate':
        return 'Inappropriate content';
      case 'scam':
        return 'Scam or fraud';
      case 'harassment':
        return 'Harassment or abuse';
      default:
        return 'Other';
    }
  }

  Widget _getStatusChip(String status) {
    Color color;
    IconData icon;

    switch (status) {
      case 'pending':
        color = Colors.orange;
        icon = Icons.hourglass_empty;
        break;
      case 'reviewed':
        color = Colors.blue;
        icon = Icons.visibility;
        break;
      case 'resolved':
        color = Colors.green;
        icon = Icons.check_circle;
        break;
      default:
        color = Colors.grey;
        icon = Icons.help;
    }

    return Chip(
      label: Text(
        status.toUpperCase(),
        style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold),
      ),
      avatar: Icon(icon, size: 16, color: color),
      backgroundColor: color.withOpacity(0.1),
      side: BorderSide(color: color),
    );
  }
}
