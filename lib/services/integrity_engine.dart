import '../data/models.dart';
import '../data/settings.dart';

class DetectorInfo {
  const DetectorInfo(this.key, this.label, this.description, this.weight, this.severity);

  final String key;
  final String label;
  final String description;
  final double weight;
  final String severity;
}

/// Offline, rules-based risk scoring and escalation. Works with no AI and no
/// internet.
class IntegrityEngine {
  IntegrityEngine._();

  static const detectors = <DetectorInfo>[
    DetectorInfo('lifecycle', 'Leaving the app', 'App moved to background during the exam', 8, 'high'),
    DetectorInfo('screenOff', 'Screen off', 'Screen turned off or locked', 3, 'low'),
    DetectorInfo('appSwitch', 'App switch', 'Another app came to the foreground', 6, 'medium'),
    DetectorInfo('splitScreen', 'Split screen', 'Multi-window or split-screen mode', 10, 'high'),
    DetectorInfo('pip', 'Picture-in-picture', 'Picture-in-picture mode', 10, 'high'),
    DetectorInfo('overlay', 'Overlay permission', 'Another app can draw over this app', 15, 'critical'),
    DetectorInfo('displayChange', 'Display size change', 'Screen size, density or font scale changed', 5, 'medium'),
    DetectorInfo('rotation', 'Rotation', 'Device rotated during the exam', 1, 'info'),
    DetectorInfo('keyboard', 'Keyboard change', 'Keyboard opened or closed', 0.5, 'info'),
    DetectorInfo('paste', 'Paste attempt', 'Text pasted into an answer field', 10, 'high'),
    DetectorInfo('multiTouch', 'Multiple fingers', 'Three or more fingers on the screen', 4, 'medium'),
    DetectorInfo('longGesture', 'Long gesture', 'Long press or swipe gesture', 5, 'medium'),
    DetectorInfo('volume', 'Volume key', 'Volume key pressed during the exam', 6, 'medium'),
    DetectorInfo('screenshot', 'Screenshot attempt', 'Screenshot or screen recording attempt', 12, 'high'),
    DetectorInfo('debugger', 'Debugger / ADB', 'USB debugging or a debugger is attached', 25, 'critical'),
    DetectorInfo('root', 'Rooted device', 'Device appears to be rooted', 15, 'high'),
    DetectorInfo('emulator', 'Emulator', 'App is running on an emulator', 10, 'medium'),
    DetectorInfo('noFace', 'No face detected', 'Presence check found no face', 8, 'medium'),
    DetectorInfo('multipleFaces', 'Multiple faces', 'Presence check found more than one face', 12, 'high'),
    DetectorInfo('presenceUnavailable', 'Presence check', 'Camera presence check could not run', 0, 'info'),
    DetectorInfo('aiModerator', 'AI moderator note', 'Live AI moderator assessment', 0, 'info'),
  ];

  static DetectorInfo? infoFor(String type) {
    for (final d in detectors) {
      if (d.key == type) return d;
    }
    return null;
  }

  static String labelFor(String type) => infoFor(type)?.label ?? type;

  static double baseWeight(String type) => infoFor(type)?.weight ?? 2;

  static String severityFor(String type) => infoFor(type)?.severity ?? 'low';

  /// Risk added by an event, adjusted for the strictness level.
  static double deltaFor(String type, Strictness strictness) {
    final multiplier = switch (strictness) {
      Strictness.relaxed => 0.7,
      Strictness.standard => 1.0,
      Strictness.strict => 1.4,
    };
    return baseWeight(type) * multiplier;
  }

  static double clampRisk(double risk) => risk.clamp(0.0, 100.0).toDouble();

  static String ratingFor(double risk) {
    if (risk < 10) return 'clean';
    if (risk < 30) return 'low';
    if (risk < 55) return 'moderate';
    if (risk < 80) return 'high';
    return 'critical';
  }

  static String ratingLabel(String rating) {
    switch (rating) {
      case 'clean':
        return 'Clean';
      case 'low':
        return 'Low risk';
      case 'moderate':
        return 'Moderate risk';
      case 'high':
        return 'High risk';
      case 'critical':
        return 'Critical risk';
      default:
        return rating;
    }
  }

  /// 0 = no warning, 1 = warning, 2 = final warning, 3 = auto-submit.
  static int warningStage(double risk, ProctorSettings settings) {
    if (!settings.warningsEnabled) {
      if (settings.autoSubmitEnabled && risk >= settings.autoSubmitThreshold) return 3;
      return 0;
    }
    if (settings.autoSubmitEnabled && risk >= settings.autoSubmitThreshold) return 3;
    if (risk >= 60) return 2;
    if (risk >= 30) return 1;
    return 0;
  }

  static String warningMessage(int stage) {
    switch (stage) {
      case 1:
        return 'Warning: unusual activity was detected. Keep your eyes on your own paper.';
      case 2:
        return 'Final warning: further flags will end this exam automatically.';
      case 3:
        return 'The exam is being submitted because the integrity limit was reached.';
      default:
        return '';
    }
  }

  static IntegrityReport buildReport({
    required String attemptId,
    required List<ProctorEvent> events,
    required ProctorSettings settings,
    required bool autoSubmitted,
    required int warningsIssued,
  }) {
    final risk = clampRisk(events.fold<double>(0, (sum, e) => sum + e.riskDelta));
    final rating = ratingFor(risk);
    final counts = <String, int>{};
    for (final e in events) {
      counts[e.type] = (counts[e.type] ?? 0) + 1;
    }
    final top = counts.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final summary = StringBuffer();
    if (events.isEmpty) {
      summary.write('No integrity events were recorded during this exam.');
    } else {
      summary.write('${events.length} integrity event${events.length == 1 ? '' : 's'} recorded. ');
      summary.write('Risk score ${risk.toStringAsFixed(0)}/100 (${ratingLabel(rating)}). ');
      if (top.isNotEmpty) {
        summary.write('Most frequent: ${top.take(3).map((e) => '${labelFor(e.key)} x${e.value}').join(', ')}. ');
      }
      if (autoSubmitted) summary.write('The exam was submitted automatically. ');
      if (warningsIssued > 0) summary.write('$warningsIssued warning(s) were shown to the learner.');
    }
    return IntegrityReport(
      attemptId: attemptId,
      riskScore: risk,
      rating: rating,
      summary: summary.toString().trim(),
      events: events,
      autoSubmitted: autoSubmitted,
      generatedAtMs: DateTime.now().millisecondsSinceEpoch,
      warningsIssued: warningsIssued,
    );
  }
}
