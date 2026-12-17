import 'package:flutter/material.dart';
import 'package:cloud_functions/cloud_functions.dart';

/// Report dialog for users to report content
class ReportDialog extends StatefulWidget {
  final String itemType; // 'listing', 'user', 'message'
  final String itemId;

  const ReportDialog({Key? key, required this.itemType, required this.itemId})
    : super(key: key);

  @override
  State<ReportDialog> createState() => _ReportDialogState();
}

class _ReportDialogState extends State<ReportDialog> {
  String _selectedReason = 'spam';
  final TextEditingController _descriptionController = TextEditingController();
  bool _isSubmitting = false;

  final List<Map<String, String>> _reasons = [
    {'value': 'spam', 'label': 'Spam or misleading'},
    {'value': 'inappropriate', 'label': 'Inappropriate content'},
    {'value': 'scam', 'label': 'Scam or fraud'},
    {'value': 'harassment', 'label': 'Harassment or abuse'},
    {'value': 'other', 'label': 'Other'},
  ];

  Future<void> _submitReport() async {
    setState(() => _isSubmitting = true);

    try {
      final result = await FirebaseFunctions.instance
          .httpsCallable('reportContent')
          .call({
            'itemType': widget.itemType,
            'itemId': widget.itemId,
            'reason': _selectedReason,
            'description': _descriptionController.text.trim(),
          });

      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              result.data['message'] ?? 'Report submitted successfully',
            ),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to submit report: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Report this item'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Please select a reason for reporting:',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
            ),
            const SizedBox(height: 12),
            ..._reasons.map((reason) {
              return RadioListTile<String>(
                title: Text(reason['label']!),
                value: reason['value']!,
                groupValue: _selectedReason,
                onChanged:
                    _isSubmitting
                        ? null
                        : (value) {
                          setState(() => _selectedReason = value!);
                        },
                contentPadding: EdgeInsets.zero,
              );
            }).toList(),
            const SizedBox(height: 16),
            TextField(
              controller: _descriptionController,
              decoration: const InputDecoration(
                labelText: 'Additional details (optional)',
                border: OutlineInputBorder(),
                hintText: 'Provide more information...',
              ),
              maxLines: 3,
              enabled: !_isSubmitting,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isSubmitting ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: _isSubmitting ? null : _submitReport,
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.red,
            foregroundColor: Colors.white,
          ),
          child:
              _isSubmitting
                  ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                    ),
                  )
                  : const Text('Submit Report'),
        ),
      ],
    );
  }

  @override
  void dispose() {
    _descriptionController.dispose();
    super.dispose();
  }
}

/// Helper function to show report dialog
void showReportDialog(BuildContext context, String itemType, String itemId) {
  showDialog(
    context: context,
    builder: (context) => ReportDialog(itemType: itemType, itemId: itemId),
  );
}
