import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class BatteryOptimizationBridge {
  static const MethodChannel _channel = MethodChannel('com.example.aheeapp/system');

  static bool get isSupported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static Future<bool?> isIgnoringBatteryOptimizations() async {
    if (!isSupported) return null;
    try {
      return await _channel.invokeMethod<bool>('isIgnoringBatteryOptimizations');
    } catch (_) {
      return null;
    }
  }

  static Future<bool> openBatteryOptimizationSettings() async {
    if (!isSupported) return false;
    try {
      final ok =
          await _channel.invokeMethod<bool>('openBatteryOptimizationSettings');
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }
}
