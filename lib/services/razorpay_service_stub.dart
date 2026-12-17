/// Fallback implementation for unsupported platforms
class RazorpayService {
  void openCheckout({
    required String key,
    required String orderId,
    required int amount,
    required void Function(String paymentId, String orderId, String signature)
    onSuccess,
    required void Function(String error) onFailure,
  }) {
    onFailure('Razorpay is not supported on this platform');
  }

  void dispose() {}
}
