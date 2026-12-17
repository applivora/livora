package com.livora.app

import android.util.Log
import com.razorpay.Checkout
import com.razorpay.PaymentData
import com.razorpay.PaymentResultWithDataListener
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugins.googlemobileads.GoogleMobileAdsPlugin
import org.json.JSONObject

class MainActivity : FlutterActivity(), PaymentResultWithDataListener {

    companion object {
        // Must match the channel name in lib/services/razorpay_mobile.dart
        private const val RAZORPAY_CHANNEL = "com.example.buddy/razorpay"
        private const val TAG = "LivoraRazorpay"
    }

    /** Pending Dart call waiting for the checkout result (one at a time). */
    private var pendingResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        GoogleMobileAdsPlugin.registerNativeAdFactory(
            flutterEngine,
            "livoraNativeAd",
            LivoraNativeAdFactory(context)
        )

        // Warm up the Razorpay checkout so it opens faster.
        Checkout.preload(applicationContext)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, RAZORPAY_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "startPayment" -> startPayment(call.arguments, result)
                    else -> result.notImplemented()
                }
            }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        super.cleanUpFlutterEngine(flutterEngine)
        GoogleMobileAdsPlugin.unregisterNativeAdFactory(flutterEngine, "livoraNativeAd")
    }

    private fun startPayment(arguments: Any?, result: MethodChannel.Result) {
        if (pendingResult != null) {
            result.error("PAYMENT_IN_PROGRESS", "A payment is already in progress", null)
            return
        }

        @Suppress("UNCHECKED_CAST")
        val args = arguments as? Map<String, Any?>
        val key = args?.get("key") as? String
        if (args == null || key.isNullOrBlank()) {
            result.error("INVALID_ARGS", "Missing Razorpay key or payment options", null)
            return
        }

        try {
            // Everything except the key goes into the checkout options.
            val options = JSONObject(args.filterKeys { it != "key" })
            Log.d(TAG, "Opening checkout (${if (key.startsWith("rzp_test")) "TEST" else "LIVE"} mode)")

            val checkout = Checkout()
            checkout.setKeyID(key)
            pendingResult = result
            checkout.open(this, options)
        } catch (e: Exception) {
            pendingResult = null
            Log.e(TAG, "Failed to open checkout", e)
            result.error("CHECKOUT_ERROR", e.message ?: "Could not open payment screen", null)
        }
    }

    override fun onPaymentSuccess(razorpayPaymentId: String?, data: PaymentData?) {
        val result = pendingResult ?: return
        pendingResult = null
        result.success(
            mapOf(
                "razorpay_payment_id" to (data?.paymentId ?: razorpayPaymentId ?: ""),
                "razorpay_order_id" to (data?.orderId ?: ""),
                "razorpay_signature" to (data?.signature ?: "")
            )
        )
    }

    override fun onPaymentError(code: Int, response: String?, data: PaymentData?) {
        val result = pendingResult ?: return
        pendingResult = null
        Log.w(TAG, "Payment error code=$code response=$response")

        // Razorpay returns a JSON string; pull out the human-readable reason.
        val message = try {
            val err = JSONObject(response ?: "").optJSONObject("error")
            err?.optString("description")
                ?.takeIf { it.isNotBlank() && it != "undefined" && it != "null" }
                ?: err?.optString("reason")?.takeIf { it == "payment_error" }
                    ?.let { "Payment was not completed. Please try again" }
        } catch (_: Exception) {
            null
        } ?: when (code) {
            Checkout.PAYMENT_CANCELED -> "Payment cancelled"
            Checkout.NETWORK_ERROR -> "Network error. Check your connection and try again"
            else -> response ?: "Payment failed"
        }

        result.error(
            if (code == Checkout.PAYMENT_CANCELED) "PAYMENT_CANCELLED" else "PAYMENT_FAILED",
            message,
            mapOf("code" to code)
        )
    }
}
