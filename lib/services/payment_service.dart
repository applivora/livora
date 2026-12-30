import 'package:flutter/material.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:buddy/services/server.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'razorpay_service.dart';
import 'optimized_data_service.dart';

class PaymentService {
  static final PaymentService _instance = PaymentService._internal();

  factory PaymentService() => _instance;

  PaymentService._internal();

  final RazorpayService _razorpayService = RazorpayService();

  Function(String)? _onSuccess;
  Function(String)? _onFailure;
  String? _currentOrderDocId; // NEW: payment_orders doc ID
  String? _currentRazorpayOrderId;

  Future<void> initiatePayment({
    required BuildContext context,
    required String planId,
    required String listingId,
    required String type,
    required Function(String) onSuccess,
    required Function(String) onFailure,
    Future<void> Function()?
    onPaymentGatewaySuccess, // DEPRECATED - no longer used
  }) async {
    _onSuccess = onSuccess;
    _onFailure = onFailure;

    try {
      _showLoading(context, "Initializing payment...");

      // 1. Create Order via Cloud Function (creates payment_orders doc)
      final result = await callServer<dynamic>('createPaymentOrder', {
        'planId': planId,
        'listingId': listingId,
        'type': type,
      });

      final data = result.data as Map<dynamic, dynamic>;
      final String orderDocId = data['orderDocId']; // NEW - for polling
      final String razorpayOrderId = data['orderId']; // Razorpay order ID
      final String keyId = data['keyId'];
      final int amount = data['amount'];

      _currentOrderDocId = orderDocId;
      _currentRazorpayOrderId = razorpayOrderId;

      if (!context.mounted) return;
      Navigator.pop(context); // Hide loading

      // 2. Open Razorpay Checkout (NO listing creation here!)
      _razorpayService.openCheckout(
        key: keyId,
        orderId: razorpayOrderId,
        amount: amount,
        onSuccess: (paymentId, orderId, signature) {
          // Just verify and poll - don't create anything yet
          _verifyAndPoll(context, paymentId, signature);
        },
        onFailure: (error) {
          _onFailure?.call(error);
        },
      );
    } catch (e) {
      if (context.mounted && Navigator.canPop(context)) {
        Navigator.pop(context);
      }
      _onFailure?.call('Initialization failed: ${e.toString()}');
      debugPrint("Payment Init Error: $e");
    }
  }

  /// Verifies payment signature and polls payment_orders until fulfillment completes
  void _verifyAndPoll(
    BuildContext context,
    String paymentId,
    String signature,
  ) async {
    try {
      if (!context.mounted) return;
      _showLoading(context, "Verifying payment...");

      // 1. Ask the server to check the payment with Razorpay. If it cannot
      // right now, the webhook or the recovery job still finishes the order,
      // so keep watching it.
      try {
        await callServer<dynamic>('verifyPaymentSignature', {
          'orderId': _currentRazorpayOrderId,
          'paymentId': paymentId,
          'signature': signature,
        });
      } on FirebaseFunctionsException catch (e) {
        debugPrint('Payment not confirmed yet: ${e.code}');
        if (e.code == 'permission-denied') {
          if (context.mounted && Navigator.canPop(context)) {
            Navigator.pop(context);
          }
          _onFailure?.call('Verification failed: ${e.message}');
          return;
        }
      }

      // 2. Poll payment_orders until status is 'completed'
      if (!context.mounted) return;
      Navigator.pop(context); // Hide "Verifying..."
      _showLoading(context, "Activating...");

      const maxAttempts = 20; // 20 seconds max
      for (int i = 0; i < maxAttempts; i++) {
        try {
          final orderDoc =
              await FirebaseFirestore.instance
                  .collection('payment_orders')
                  .doc(_currentOrderDocId)
                  .get();

          if (!orderDoc.exists) {
            throw Exception("Order not found");
          }

          final status = orderDoc.data()?['status'];
          final fulfillmentStatus = orderDoc.data()?['fulfillmentStatus'];

          debugPrint(
            "Poll attempt $i: status=$status, fulfillmentStatus=$fulfillmentStatus",
          );

          if (status == 'completed' && fulfillmentStatus == 'completed') {
            // Success! Listing is now active
            if (context.mounted && Navigator.canPop(context)) {
              Navigator.pop(context);
            }

            // Clear data cache to show newly listed properties
            final dataService = OptimizedDataService();
            dataService.clearCollectionCache('rooms_');
            dataService.clearCollectionCache('hostels_');
            dataService.clearCollectionCache('services_');
            dataService.clearCollectionCache('flatmates_');

            _onSuccess?.call(paymentId);
            return;
          } else if (orderDoc.data()?['needsReview'] == true) {
            if (context.mounted && Navigator.canPop(context)) {
              Navigator.pop(context);
            }
            _onFailure?.call(
              "Payment received. Our team needs to check it before activating.",
            );
            return;
          }

        } catch (e) {
          debugPrint("Poll error: $e");
          // Continue polling even if one attempt fails
        }
        // Also after an error, or a dropped connection uses up every attempt
        await Future.delayed(const Duration(seconds: 1));
      }

      // Timeout - payment successful but fulfillment taking too long
      if (context.mounted && Navigator.canPop(context)) {
        Navigator.pop(context);
      }
      _onFailure?.call(
        "Payment successful! It will activate within 15 minutes. If not, please contact support with order ID: $_currentOrderDocId",
      );
    } catch (e) {
      if (context.mounted && Navigator.canPop(context)) {
        Navigator.pop(context);
      }
      _onFailure?.call("Verification failed: ${e.toString()}");
    }
  }

  void _showLoading(BuildContext context, String message) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext dialogContext) {
        final theme = Theme.of(dialogContext);
        // The payment flow closes this itself. If back closed it, the flow
        // would close the page underneath instead.
        return PopScope(
          canPop: false,
          child: Center(
            child: Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: theme.cardColor,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const CircularProgressIndicator(),
                  const SizedBox(height: 16),
                  Text(
                    message,
                    style: TextStyle(color: theme.textTheme.bodyMedium?.color),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
