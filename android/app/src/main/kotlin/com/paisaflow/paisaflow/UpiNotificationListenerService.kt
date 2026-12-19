package com.paisaflow.paisaflow

import android.app.Notification
import android.content.Context
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification
import org.json.JSONArray
import org.json.JSONObject

/**
 * Play-Store-safe, strictly on-device listener for GPay, PhonePe, Paytm, BHIM, and bank alerts.
 * Queues raw payment notifications locally so nothing is lost when Flutter is killed.
 */
class UpiNotificationListenerService : NotificationListenerService() {

    companion object {
        const val PREFS_NAME = "paisaflow_upi_bridge"
        const val KEY_QUEUE = "pending_notifications_json"
        const val KEY_ALLOWED = "allowed_packages"

        val DEFAULT_PACKAGES = setOf(
            "com.google.android.apps.nbu.paisa.user", // Google Pay
            "com.phonepe.app",                        // PhonePe
            "net.one97.paytm",                        // Paytm
            "in.org.npci.upiapp",                     // BHIM
            "com.csam.icici.bank.imobile",            // ICICI iMobile
            "com.snapwork.hdfc",                      // HDFC Bank
            "com.sbi.lotusintouch"                    // YONO SBI
        )

        private val AMOUNT_HINT = Regex("""(?:₹|rs\.?|inr)\s*[0-9]""", RegexOption.IGNORE_CASE)
    }

    override fun onNotificationPosted(sbn: StatusBarNotification?) {
        sbn ?: return
        val pkg = sbn.packageName ?: return
        val prefs = getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val allowed = prefs.getStringSet(KEY_ALLOWED, DEFAULT_PACKAGES) ?: DEFAULT_PACKAGES
        if (!allowed.contains(pkg)) return

        val extras = sbn.notification?.extras ?: return
        val title = extras.getCharSequence(Notification.EXTRA_TITLE)?.toString().orEmpty().trim()
        val text = extras.getCharSequence(Notification.EXTRA_TEXT)?.toString().orEmpty().trim()
        val bigText = extras.getCharSequence(Notification.EXTRA_BIG_TEXT)?.toString().orEmpty().trim()
        val body = if (bigText.length > text.length) bigText else text
        val combined = "$title $body".trim()

        if (combined.isEmpty() || !AMOUNT_HINT.containsMatchIn(combined)) return

        val entry = JSONObject().apply {
            put("packageName", pkg)
            put("title", title)
            put("body", body)
            put("timestampMs", sbn.postTime)
        }

        val currentRaw = prefs.getString(KEY_QUEUE, "[]") ?: "[]"
        val arr = try {
            JSONArray(currentRaw)
        } catch (_: Exception) {
            JSONArray()
        }
        arr.put(entry)
        // Cap queue at 200 items to keep prefs tiny.
        val trimmed = JSONArray()
        val start = (arr.length() - 200).coerceAtLeast(0)
        for (i in start until arr.length()) {
            trimmed.put(arr.get(i))
        }
        prefs.edit().putString(KEY_QUEUE, trimmed.toString()).apply()
    }
}
