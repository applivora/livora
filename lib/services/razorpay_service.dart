import 'razorpay_stub.dart'
    if (dart.library.html) 'razorpay_web.dart'
    if (dart.library.io) 'razorpay_mobile.dart';

abstract class RazorpayService {
  void openCheckout({
    required String key,
    required String orderId,
    required int amount,
    required Function(String paymentId, String orderId, String signature)
    onSuccess,
    required Function(String error) onFailure,
  });

  factory RazorpayService() => getRazorpayService();
}
