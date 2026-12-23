import 'package:flutter_test/flutter_test.dart';
import 'package:matric_mock/data/models.dart';
import 'package:matric_mock/data/settings.dart';
import 'package:matric_mock/services/integrity_engine.dart';

ProctorEvent _event(String type, {double? delta, ProctorSettings? settings}) {
  final s = settings ?? ProctorSettings();
  return ProctorEvent(
    attemptId: 'attempt-1',
    timestampMs: DateTime(2026, 11, 3, 9).millisecondsSinceEpoch,
    type: type,
    severity: IntegrityEngine.severityFor(type),
    detail: 'test event',
    riskDelta: delta ?? IntegrityEngine.deltaFor(type, s.strictness),
  );
}

void main() {
  group('Risk weights', () {
    test('known detector weights', () {
      expect(IntegrityEngine.baseWeight('lifecycle'), 8);
      expect(IntegrityEngine.baseWeight('paste'), 10);
      expect(IntegrityEngine.baseWeight('debugger'), 25);
      expect(IntegrityEngine.baseWeight('rotation'), 1);
      expect(IntegrityEngine.baseWeight('unknown'), 2);
    });

    test('strictness scales the risk delta', () {
      expect(IntegrityEngine.deltaFor('paste', Strictness.standard), 10);
      expect(IntegrityEngine.deltaFor('paste', Strictness.relaxed), closeTo(7, 0.001));
      expect(IntegrityEngine.deltaFor('paste', Strictness.strict), closeTo(14, 0.001));
    });

    test('risk is clamped to 0..100', () {
      expect(IntegrityEngine.clampRisk(-5), 0);
      expect(IntegrityEngine.clampRisk(140), 100);
    });

    test('rating bands', () {
      expect(IntegrityEngine.ratingFor(0), 'clean');
      expect(IntegrityEngine.ratingFor(9.9), 'clean');
      expect(IntegrityEngine.ratingFor(10), 'low');
      expect(IntegrityEngine.ratingFor(30), 'moderate');
      expect(IntegrityEngine.ratingFor(55), 'high');
      expect(IntegrityEngine.ratingFor(80), 'critical');
    });
  });

  group('Escalation', () {
    test('warning stages use the 30 and 60 thresholds', () {
      final settings = ProctorSettings();
      expect(IntegrityEngine.warningStage(0, settings), 0);
      expect(IntegrityEngine.warningStage(29.9, settings), 0);
      expect(IntegrityEngine.warningStage(30, settings), 1);
      expect(IntegrityEngine.warningStage(59.9, settings), 1);
      expect(IntegrityEngine.warningStage(60, settings), 2);
    });

    test('auto-submit only when enabled and above the threshold', () {
      final off = ProctorSettings(autoSubmitEnabled: false);
      final on = ProctorSettings(autoSubmitEnabled: true, autoSubmitThreshold: 85);
      expect(IntegrityEngine.warningStage(95, off), 2);
      expect(IntegrityEngine.warningStage(84, on), 2);
      expect(IntegrityEngine.warningStage(85, on), 3);
    });

    test('warnings can be disabled', () {
      final settings = ProctorSettings(warningsEnabled: false);
      expect(IntegrityEngine.warningStage(50, settings), 0);
      expect(
        IntegrityEngine.warningStage(
          90,
          ProctorSettings(warningsEnabled: false, autoSubmitEnabled: true),
        ),
        3,
      );
    });

    test('auto-submit threshold is clamped in settings', () {
      final parsed = ProctorSettings.fromJson({'autoSubmitThreshold': 500});
      expect(parsed.autoSubmitThreshold, 100);
      final low = ProctorSettings.fromJson({'autoSubmitThreshold': 1});
      expect(low.autoSubmitThreshold, 40);
    });
  });

  group('Report', () {
    test('sums event risk and caps the score', () {
      final events = [
        _event('lifecycle'), // 8
        _event('paste'), // 10
        _event('volume'), // 6
      ];
      final report = IntegrityEngine.buildReport(
        attemptId: 'attempt-1',
        events: events,
        settings: ProctorSettings(),
        autoSubmitted: false,
        warningsIssued: 0,
      );
      expect(report.riskScore, 24);
      expect(report.rating, 'low');
      expect(report.events.length, 3);
      expect(report.summary, contains('3 integrity events'));
    });

    test('critical events cap at 100 and raise the rating', () {
      final events = List.generate(6, (_) => _event('overlay')); // 15 each = 90
      final report = IntegrityEngine.buildReport(
        attemptId: 'attempt-1',
        events: events,
        settings: ProctorSettings(),
        autoSubmitted: true,
        warningsIssued: 2,
      );
      expect(report.riskScore, 90);
      expect(report.rating, 'critical');
      expect(report.autoSubmitted, isTrue);
      expect(report.summary, contains('submitted automatically'));
      expect(report.summary, contains('2 warning'));
    });

    test('clean attempt has an empty report message', () {
      final report = IntegrityEngine.buildReport(
        attemptId: 'attempt-1',
        events: const [],
        settings: ProctorSettings(),
        autoSubmitted: false,
        warningsIssued: 0,
      );
      expect(report.riskScore, 0);
      expect(report.rating, 'clean');
      expect(report.summary, contains('No integrity events'));
    });

    test('report survives a JSON round trip', () {
      final report = IntegrityEngine.buildReport(
        attemptId: 'attempt-1',
        events: [_event('paste'), _event('multiTouch')],
        settings: ProctorSettings(),
        autoSubmitted: false,
        warningsIssued: 0,
      );
      final decoded = IntegrityReport.fromJson(report.toJson());
      expect(decoded.riskScore, report.riskScore);
      expect(decoded.events.length, 2);
      expect(decoded.rating, report.rating);
    });
  });
}
