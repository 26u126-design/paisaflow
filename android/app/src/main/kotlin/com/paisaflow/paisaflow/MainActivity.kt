package com.paisaflow.paisaflow

import android.content.Context
import android.content.Intent
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray

class MainActivity : FlutterActivity() {
    companion object {
        const val CHANNEL = "com.paisaflow/upi_bridge"
        const val ACTION_OPEN_CASH = "com.paisaflow.OPEN_CASH_ENTRY"
    }

    private var pendingLaunchAction: String? = null

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        if (intent.action == ACTION_OPEN_CASH) {
            pendingLaunchAction = "open_cash_entry"
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        if (intent?.action == ACTION_OPEN_CASH) {
            pendingLaunchAction = "open_cash_entry"
        }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "isNotificationAccessGranted" -> {
                        val enabled = Settings.Secure.getString(
                            contentResolver,
                            "enabled_notification_listeners"
                        ).orEmpty()
                        result.success(enabled.contains(packageName))
                    }

                    "openNotificationAccessSettings" -> {
                        val i = Intent(Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS)
                        i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        startActivity(i)
                        result.success(null)
                    }

                    "updateAllowedPackages" -> {
                        val pkgs = call.argument<List<String>>("packages") ?: emptyList()
                        getSharedPreferences(
                            UpiNotificationListenerService.PREFS_NAME,
                            Context.MODE_PRIVATE
                        ).edit()
                            .putStringSet(UpiNotificationListenerService.KEY_ALLOWED, pkgs.toSet())
                            .apply()
                        result.success(null)
                    }

                    "drainPending" -> {
                        val prefs = getSharedPreferences(
                            UpiNotificationListenerService.PREFS_NAME,
                            Context.MODE_PRIVATE
                        )
                        val raw = prefs.getString(UpiNotificationListenerService.KEY_QUEUE, "[]") ?: "[]"
                        val arr = try {
                            JSONArray(raw)
                        } catch (_: Exception) {
                            JSONArray()
                        }
                        val out = mutableListOf<Map<String, Any>>()
                        for (i in 0 until arr.length()) {
                            val obj = arr.optJSONObject(i) ?: continue
                            out.add(
                                mapOf(
                                    "packageName" to obj.optString("packageName"),
                                    "title" to obj.optString("title"),
                                    "body" to obj.optString("body"),
                                    "timestampMs" to obj.optLong("timestampMs")
                                )
                            )
                        }
                        prefs.edit().putString(UpiNotificationListenerService.KEY_QUEUE, "[]").apply()
                        result.success(out)
                    }

                    "consumeLaunchAction" -> {
                        val action = pendingLaunchAction
                        pendingLaunchAction = null
                        result.success(action)
                    }

                    else -> result.notImplemented()
                }
            }
    }
}
