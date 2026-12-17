// Mobile-only file (imported conditionally)
import 'package:flutter/services.dart';
import 'razorpay_service.dart';

class RazorpayMobileService implements RazorpayService {
  static const MethodChannel _channel = MethodChannel(
    'com.example.buddy/razorpay',
  );

  @override
  void openCheckout({
    required String key,
    required String orderId,
    required int amount,
    required Function(String, String, String) onSuccess,
    required Function(String) onFailure,
  }) async {
    try {
      final options = {
        'key': key,
        'order_id': orderId,
        'amount': amount,
        'currency': 'INR',
        'name': 'Livora',
        'description': 'Premium Service Upgrade',
        'theme': {'color': '#6C63FF'},
      };

      final result = await _channel.invokeMethod('startPayment', options);

      if (result is Map) {
        final paymentId = result['razorpay_payment_id']?.toString() ?? '';
        final responseOrderId = result['razorpay_order_id']?.toString() ?? '';
        final signature = result['razorpay_signature']?.toString() ?? '';

        if (paymentId.isEmpty || signature.isEmpty) {
          onFailure('Payment succeeded but returned empty data');
        } else {
          onSuccess(paymentId, responseOrderId, signature);
        }
      }
    } on MissingPluginException {
      onFailure(
        'Payment gateway is currently supported on Android and Web devices. Support for iOS native checkout is coming soon.',
      );
    } on PlatformException catch (e) {
      onFailure('Payment Failed: ${e.message}');
    } catch (e) {
      onFailure('Unexpected error: $e');
    }
  }
}

RazorpayService getRazorpayService() => RazorpayMobileService();
