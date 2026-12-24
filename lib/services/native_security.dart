import 'dart:async';

import 'package:flutter/services.dart';

/// Bridge to the Kotlin security layer (FLAG_SECURE, screenshot detection,
/// overlay/multi-window/PiP/debugger/root checks, volume keys).
class NativeSecurity {
  NativeSecurity._();

  static const MethodChannel _channel = MethodChannel('com.steamytooolz.matricmock/security');
  static final StreamController<Map<String, String>> _events =
      StreamController<Map<String, String>>.broadcast();
  static bool _handlerSet = false;

  static Stream<Map<String, String>> get events => _events.stream;

  static void _ensureHandler() {
    if (_handlerSet) return;
    _handlerSet = true;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'nativeEvent' && call.arguments is Map) {
        final map = (call.arguments as Map).cast<String, dynamic>();
        _events.add({
          'type': (map['type'] ?? 'unknown').toString(),
          'detail': (map['detail'] ?? '').toString(),
        });
      }
      return null;
    });
  }

  static Future<T?> _invoke<T>(String method, [dynamic args]) async {
    _ensureHandler();
    try {
      return await _channel.invokeMethod<T>(method, args);
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  static Future<void> setSecure(bool enabled) async {
    await _invoke<bool>('setSecure', enabled);
  }

  static Future<void> startScreenshotDetection() async {
    await _invoke<bool>('startScreenshotDetection');
  }

  static Future<void> stopScreenshotDetection() async {
    await _invoke<bool>('stopScreenshotDetection');
  }

  static Future<bool> isDebuggerAttached() async => (await _invoke<bool>('isDebuggerAttached')) ?? false;

  static Future<bool> isRooted() async => (await _invoke<bool>('isRooted')) ?? false;

  static Future<bool> isOverlayActive() async => (await _invoke<bool>('isOverlayActive')) ?? false;

  static Future<bool> isMultiWindow() async => (await _invoke<bool>('isMultiWindow')) ?? false;

  static Future<bool> isPictureInPicture() async =>
      (await _invoke<bool>('isPictureInPicture')) ?? false;

  static Future<bool> isEmulator() async => (await _invoke<bool>('isEmulator')) ?? false;

  /// Starts the Android foreground service with a persistent exam notification.
  static Future<void> startExamService(String title) async {
    await _invoke<bool>('startExamService', title);
  }

  /// Stops the foreground service and removes the exam notification.
  static Future<void> stopExamService() async {
    await _invoke<bool>('stopExamService');
  }

  /// Keeps the CPU awake so the wall-clock timer keeps running.
  static Future<void> acquireWakeLock() async {
    await _invoke<bool>('acquireWakeLock');
  }

  static Future<void> releaseWakeLock() async {
    await _invoke<bool>('releaseWakeLock');
  }

  /// Opens the system battery optimisation exemption request for this app.
  static Future<bool> requestBatteryExemption() async =>
      (await _invoke<bool>('requestBatteryExemption')) ?? false;

  static Future<bool> isIgnoringBatteryOptimizations() async =>
      (await _invoke<bool>('isIgnoringBatteryOptimizations')) ?? true;
}
