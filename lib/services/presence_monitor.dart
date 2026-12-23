import 'dart:async';
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';

/// Optional, consent-based front-camera presence check.
///
/// Takes a low-resolution still every 25 seconds and counts faces with ML Kit,
/// fully offline. Photos are deleted immediately after analysis and never leave
/// the device.
class PresenceMonitor {
  PresenceMonitor({required this.onEvent});

  final void Function(String type, String detail) onEvent;

  CameraController? _controller;
  FaceDetector? _detector;
  Timer? _timer;
  bool _running = false;
  bool _busy = false;

  bool get isRunning => _running;

  Future<String?> start() async {
    if (_running) return null;
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) return 'No camera found on this device.';
      final front = cameras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.front,
        orElse: () => cameras.first,
      );
      final controller = CameraController(
        front,
        ResolutionPreset.low,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.jpeg,
      );
      await controller.initialize();
      _controller = controller;
      _detector = FaceDetector(
        options: FaceDetectorOptions(
          performanceMode: FaceDetectorMode.fast,
          enableContours: false,
          enableLandmarks: false,
        ),
      );
      _running = true;
      _timer = Timer.periodic(const Duration(seconds: 25), (_) => _check());
      onEvent('presenceUnavailable', 'Presence check started (optional, on-device only).');
      return null;
    } catch (e) {
      onEvent('presenceUnavailable', 'Presence check could not start: $e');
      await stop();
      return 'The camera could not start: $e';
    }
  }

  Future<void> _check() async {
    if (!_running || _busy) return;
    final controller = _controller;
    final detector = _detector;
    if (controller == null || detector == null || !controller.value.isInitialized) return;
    _busy = true;
    File? file;
    try {
      final picture = await controller.takePicture();
      file = File(picture.path);
      final faces = await detector.processImage(InputImage.fromFilePath(picture.path));
      if (faces.isEmpty) {
        onEvent('noFace', 'No face detected in the presence check.');
      } else if (faces.length > 1) {
        onEvent('multipleFaces', '${faces.length} faces detected in the presence check.');
      }
    } catch (_) {
      // A failed frame is not a violation.
    } finally {
      try {
        if (file != null && await file.exists()) await file.delete();
      } catch (_) {}
      _busy = false;
    }
  }

  Future<void> stop() async {
    _running = false;
    _timer?.cancel();
    _timer = null;
    try {
      await _controller?.dispose();
    } catch (_) {}
    _controller = null;
    try {
      await _detector?.close();
    } catch (_) {}
    _detector = null;
  }
}
