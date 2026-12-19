import 'package:flutter/services.dart';

/// Native Android bridge for GPay/UPI NotificationListenerService & Quick Settings Cash Tile.
class AndroidBridge {
  static const MethodChannel _channel = MethodChannel('com.paisaflow/upi_bridge');

  static Future<bool> isNotificationAccessGranted() async {
    try {
      return await _channel.invokeMethod<bool>('isNotificationAccessGranted') ??
          false;
    } on MissingPluginException {
      return false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> openNotificationAccessSettings() async {
    try {
      await _channel.invokeMethod('openNotificationAccessSettings');
    } catch (_) {}
  }

  static Future<void> updateAllowedPackages(List<String> packages) async {
    try {
      await _channel.invokeMethod('updateAllowedPackages', {
        'packages': packages,
      });
    } catch (_) {}
  }

  static Future<List<Map<String, dynamic>>> drainPendingNotifications() async {
    try {
      final raw =
          await _channel.invokeListMethod<Map<dynamic, dynamic>>('drainPending');
      if (raw == null) return [];
      return raw.map((m) => m.map((k, v) => MapEntry(k.toString(), v))).toList();
    } catch (_) {
      return [];
    }
  }

  static Future<String?> consumeLaunchAction() async {
    try {
      return await _channel.invokeMethod<String>('consumeLaunchAction');
    } catch (_) {
      return null;
    }
  }
}
