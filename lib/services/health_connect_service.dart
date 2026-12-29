import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Lightweight zero-bloat Android Health Connect bridge (`com.todone.habit/health_connect`).
/// Checks platform availability and opens Health Connect permission management so Count &
/// Measurement habits (steps, exercise_minutes, hydration_liters, sleep_hours, mindfulness_minutes)
/// can link cleanly without adding multi-MB native SDK bloat.
class HealthConnectService {
  HealthConnectService._();
  static final HealthConnectService instance = HealthConnectService._();

  static const MethodChannel _channel =
      MethodChannel('com.todone.habit/health_connect');

  Future<bool> isAvailable() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return false;
    }
    try {
      final ok = await _channel.invokeMethod<bool>('isAvailable');
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> openHealthConnectSettings() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return false;
    }
    try {
      final opened =
          await _channel.invokeMethod<bool>('openHealthConnectSettings');
      return opened ?? false;
    } catch (_) {
      return false;
    }
  }
}
