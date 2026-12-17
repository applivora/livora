// Web-only file (imported conditionally)
library razorpay_web;

import 'dart:js_interop';
import 'razorpay_service.dart';

/// Razorpay JavaScript constructor
@JS('Razorpay')
extension type _Razorpay._(JSObject _) implements JSObject {
  external factory _Razorpay(RazorpayOptions options);
  external void open();
  external void on(String event, JSFunction callback);
}

/// Razorpay options
@JS()
@anonymous
extension type RazorpayOptions._(JSObject _) implements JSObject {
  external factory RazorpayOptions({
    String key,
    String order_id,
    int amount,
    String currency,
    JSFunction handler,
  });
}

/// Success response from Razorpay
@JS()
@anonymous
extension type RazorpayResponse._(JSObject _) implements JSObject {
  external String get razorpay_payment_id;
  external String get razorpay_order_id;
  external String get razorpay_signature;
}

/// Error response from Razorpay
@JS()
@anonymous
extension type RazorpayError._(JSObject _) implements JSObject {
  external RazorpayErrorDetail get error;
}

@JS()
@anonymous
extension type RazorpayErrorDetail._(JSObject _) implements JSObject {
  external String get description;
}

class RazorpayWebService implements RazorpayService {
  _Razorpay? _razorpay;

  @override
  void openCheckout({
    required String key,
    required String orderId,
    required int amount,
    required Function(String paymentId, String orderId, String signature)
    onSuccess,
    required Function(String error) onFailure,
  }) {
    try {
      final options = RazorpayOptions(
        key: key,
        order_id: orderId,
        amount: amount,
        currency: 'INR',
        handler:
            ((RazorpayResponse response) {
              onSuccess(
                response.razorpay_payment_id,
                response.razorpay_order_id,
                response.razorpay_signature,
              );
            }).toJS,
      );

      _razorpay = _Razorpay(options);

      _razorpay!.on(
        'payment.failed',
        ((RazorpayError error) {
          final description = error.error.description;
          onFailure(description.isNotEmpty ? description : 'Payment failed');
        }).toJS,
      );

      _razorpay!.open();
    } catch (e) {
      onFailure('Razorpay Web error: $e');
    }
  }
}

RazorpayService getRazorpayService() => RazorpayWebService();
