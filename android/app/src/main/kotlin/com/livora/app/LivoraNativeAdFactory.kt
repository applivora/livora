package com.livora.app

import android.content.Context
import android.view.LayoutInflater
import android.view.View
import android.widget.Button
import android.widget.ImageView
import android.widget.TextView
import com.google.android.gms.ads.nativead.MediaView
import com.google.android.gms.ads.nativead.NativeAd
import com.google.android.gms.ads.nativead.NativeAdView
import io.flutter.plugins.googlemobileads.GoogleMobileAdsPlugin

class LivoraNativeAdFactory(private val context: Context) : GoogleMobileAdsPlugin.NativeAdFactory {

    override fun createNativeAd(
        nativeAd: NativeAd,
        customOptions: MutableMap<String, Any>?
    ): NativeAdView {
        val layoutInflater = LayoutInflater.from(context)
        val adView = layoutInflater.inflate(R.layout.native_ad_livora, null) as NativeAdView

        // 1. Headline (Required)
        val headlineView = adView.findViewById<TextView>(R.id.ad_headline)
        headlineView.text = nativeAd.headline
        adView.headlineView = headlineView

        // 2. Body (Optional)
        val bodyView = adView.findViewById<TextView>(R.id.ad_body)
        if (!nativeAd.body.isNullOrEmpty()) {
            bodyView.text = nativeAd.body
            bodyView.visibility = View.VISIBLE
            adView.bodyView = bodyView
        } else {
            bodyView.visibility = View.GONE
        }

        // 3. Call to Action (Optional)
        val callToActionView = adView.findViewById<Button>(R.id.ad_call_to_action)
        if (!nativeAd.callToAction.isNullOrEmpty()) {
            callToActionView.text = nativeAd.callToAction
            callToActionView.visibility = View.VISIBLE
            adView.callToActionView = callToActionView
        } else {
            callToActionView.visibility = View.GONE
        }

        // 4. App Icon (Optional)
        val iconView = adView.findViewById<ImageView>(R.id.ad_app_icon)
        if (nativeAd.icon != null) {
            iconView.setImageDrawable(nativeAd.icon?.drawable)
            iconView.visibility = View.VISIBLE
            adView.iconView = iconView
        } else {
            iconView.visibility = View.GONE
        }

        // 5. Advertiser (Optional)
        val advertiserView = adView.findViewById<TextView>(R.id.ad_advertiser)
        val dotView = adView.findViewById<TextView>(R.id.ad_dot_separator)
        if (!nativeAd.advertiser.isNullOrEmpty()) {
            advertiserView.text = nativeAd.advertiser
            advertiserView.visibility = View.VISIBLE
            dotView?.visibility = View.VISIBLE
            adView.advertiserView = advertiserView
        } else {
            advertiserView.visibility = View.GONE
            dotView?.visibility = View.GONE
        }

        // 6. Media (Optional)
        val mediaView = adView.findViewById<MediaView>(R.id.ad_media)
        if (nativeAd.mediaContent != null) {
            mediaView.mediaContent = nativeAd.mediaContent
            mediaView.visibility = View.VISIBLE
            adView.mediaView = mediaView
        } else {
            mediaView.visibility = View.GONE
        }

        adView.setNativeAd(nativeAd)
        return adView
    }
}
