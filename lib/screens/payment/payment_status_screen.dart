import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'dart:async';

/// Payment Status Screen - Shows real-time payment processing status
/// Polls payment_orders collection to show user what's happening
class PaymentStatusScreen extends StatefulWidget {
  final String orderDocId;
  final String razorpayOrderId;

  const PaymentStatusScreen({
    Key? key,
    required this.orderDocId,
    required this.razorpayOrderId,
  }) : super(key: key);

  @override
  State<PaymentStatusScreen> createState() => _PaymentStatusScreenState();
}

class _PaymentStatusScreenState extends State<PaymentStatusScreen> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  Timer? _pollingTimer;
  String _status = 'pending';
  String _fulfillmentStatus = 'not_started';
  int _attempts = 0;
  String? _errorMessage;
  bool _isComplete = false;

  @override
  void initState() {
    super.initState();
    _startPolling();
  }

  @override
  void dispose() {
    _pollingTimer?.cancel();
    super.dispose();
  }

  void _startPolling() {
    // Poll every 2 seconds for status updates
    _pollingTimer = Timer.periodic(const Duration(seconds: 2), (_) {
      _checkPaymentStatus();
    });
    // Also check immediately
    _checkPaymentStatus();
  }

  Future<void> _checkPaymentStatus() async {
    try {
      final orderDoc =
          await _firestore
              .collection('payment_orders')
              .doc(widget.orderDocId)
              .get();

      if (!orderDoc.exists) {
        setState(() {
          _errorMessage = 'Payment order not found. Please contact support.';
          _isComplete = true;
        });
        _pollingTimer?.cancel();
        return;
      }

      final data = orderDoc.data()!;
      final status = data['status'] as String;
      final fulfillmentStatus = data['fulfillmentStatus'] as String;
      final attempts = (data['fulfillmentAttempts'] as int?) ?? 0;

      setState(() {
        _status = status;
        _fulfillmentStatus = fulfillmentStatus;
        _attempts = attempts;
      });

      // Check if we should stop polling
      if (status == 'completed' && fulfillmentStatus == 'completed') {
        setState(() => _isComplete = true);
        _pollingTimer?.cancel();
        // Navigate to success after 2 seconds
        Future.delayed(const Duration(seconds: 2), () {
          if (mounted) {
            Navigator.of(context).pop({'success': true});
          }
        });
      } else if (status == 'failed' || status == 'permanently_failed') {
        final errors = data['fulfillmentErrors'] as List?;
        final lastError =
            errors?.isNotEmpty == true
                ? errors!.last['error'] as String?
                : null;

        setState(() {
          _errorMessage =
              lastError ??
              'Payment verification failed. Please try again or contact support.';
          _isComplete = true;
        });
        _pollingTimer?.cancel();
      }
    } catch (e) {
      debugPrint('Error checking payment status: $e');
      // Don't stop polling on network errors, keep trying
      if (_attempts > 30) {
        // After 30 attempts (60 seconds), show error
        setState(() {
          _errorMessage =
              'Unable to verify payment status. Please check your internet connection.';
          _isComplete = true;
        });
        _pollingTimer?.cancel();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return WillPopScope(
      onWillPop: () async {
        // Prevent back button during processing
        if (!_isComplete) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Please wait while we process your payment...'),
              duration: Duration(seconds: 2),
            ),
          );
          return false;
        }
        return true;
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Payment Status'),
          automaticallyImplyLeading: _isComplete,
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _buildStatusIcon(),
                const SizedBox(height: 32),
                _buildStatusText(),
                const SizedBox(height: 16),
                _buildStatusDetails(),
                const SizedBox(height: 32),
                if (_isComplete && _errorMessage != null) _buildActionButtons(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStatusIcon() {
    if (_isComplete && _errorMessage == null) {
      // Success
      return Container(
        width: 100,
        height: 100,
        decoration: BoxDecoration(
          color: Colors.green.withOpacity(0.1),
          shape: BoxShape.circle,
        ),
        child: const Icon(Icons.check_circle, size: 60, color: Colors.green),
      );
    } else if (_isComplete && _errorMessage != null) {
      // Error
      return Container(
        width: 100,
        height: 100,
        decoration: BoxDecoration(
          color: Colors.red.withOpacity(0.1),
          shape: BoxShape.circle,
        ),
        child: const Icon(Icons.error, size: 60, color: Colors.red),
      );
    } else {
      // Processing
      return const SizedBox(
        width: 100,
        height: 100,
        child: CircularProgressIndicator(strokeWidth: 6),
      );
    }
  }

  Widget _buildStatusText() {
    String title;
    String subtitle;

    if (_isComplete && _errorMessage == null) {
      title = 'Payment Successful!';
      subtitle = 'Your listing is now active';
    } else if (_isComplete && _errorMessage != null) {
      title = 'Payment Failed';
      subtitle = _errorMessage!;
    } else {
      // Processing
      if (_status == 'pending') {
        title = 'Processing Payment...';
        subtitle = 'Please wait while we verify your payment';
      } else if (_status == 'processing') {
        if (_fulfillmentStatus == 'not_started') {
          title = 'Payment Verified';
          subtitle = 'Activating your listing...';
        } else if (_fulfillmentStatus == 'in_progress') {
          title = 'Activating Listing';
          subtitle = 'Almost done... (attempt $_attempts)';
        } else {
          title = 'Processing Payment';
          subtitle = 'Please wait...';
        }
      } else {
        title = 'Processing Payment';
        subtitle = 'This should only take a few seconds';
      }
    }

    return Column(
      children: [
        Text(
          title,
          style: Theme.of(
            context,
          ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 8),
        Text(
          subtitle,
          style: Theme.of(
            context,
          ).textTheme.bodyMedium?.copyWith(color: Colors.grey[600]),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }

  Widget _buildStatusDetails() {
    if (_isComplete) {
      return const SizedBox.shrink();
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildDetailRow('Order ID', widget.razorpayOrderId),
            const SizedBox(height: 8),
            _buildDetailRow('Status', _getStatusDisplay()),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 14),
        ),
        Text(value, style: TextStyle(color: Colors.grey[600], fontSize: 14)),
      ],
    );
  }

  String _getStatusDisplay() {
    switch (_status) {
      case 'pending':
        return 'Verifying payment';
      case 'processing':
        return 'Activating listing';
      case 'completed':
        return 'Complete';
      case 'failed':
        return 'Failed';
      default:
        return 'Processing';
    }
  }

  Widget _buildActionButtons() {
    return Column(
      children: [
        ElevatedButton(
          onPressed: () {
            Navigator.of(context).pop({'success': false, 'retry': true});
          },
          style: ElevatedButton.styleFrom(
            minimumSize: const Size(double.infinity, 50),
          ),
          child: const Text('Try Again'),
        ),
        const SizedBox(height: 12),
        TextButton(
          onPressed: () {
            Navigator.of(context).pop({'success': false, 'retry': false});
          },
          child: const Text('Go Back'),
        ),
        const SizedBox(height: 12),
        TextButton(
          onPressed: () {
            showDialog(
              context: context,
              builder:
                  (context) => AlertDialog(
                    title: const Text('Contact Support'),
                    content: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'If you encountered an issue with your payment, please contact our support team:',
                        ),
                        const SizedBox(height: 12),
                        SelectableText(
                          'Email: support@livora.com\nOrder ID: ${widget.razorpayOrderId}',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'Our team usually responds within 24 hours.',
                        ),
                      ],
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('Close'),
                      ),
                    ],
                  ),
            );
          },
          child: const Text('Contact Support'),
        ),
      ],
    );
  }
}
