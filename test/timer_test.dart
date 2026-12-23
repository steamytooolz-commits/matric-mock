import 'package:flutter_test/flutter_test.dart';
import 'package:matric_mock/data/models.dart';
import 'package:matric_mock/services/exam_timer.dart';

void main() {
  group('ExamTimer', () {
    final start = DateTime(2026, 11, 3, 9, 0, 0);

    test('counts down from the allowed time', () {
      final timer = ExamTimer(startedAt: start, allowedSeconds: 180 * 60);
      expect(timer.remainingAt(start), 10800);
      expect(timer.remainingAt(start.add(const Duration(minutes: 30))), 9000);
      expect(timer.usedAt(start.add(const Duration(minutes: 30))), 1800);
    });

    test('never goes below zero and reports expiry', () {
      final timer = ExamTimer(startedAt: start, allowedSeconds: 600);
      final after = start.add(const Duration(minutes: 15));
      expect(timer.remainingAt(after), 0);
      expect(timer.usedAt(after), 600);
      expect(timer.expiredAt(after), isTrue);
      expect(timer.expiredAt(start.add(const Duration(minutes: 9))), isFalse);
    });

    test('expires exactly at the deadline', () {
      final timer = ExamTimer(startedAt: start, allowedSeconds: 60);
      expect(timer.expiredAt(start.add(const Duration(seconds: 59))), isFalse);
      expect(timer.expiredAt(start.add(const Duration(seconds: 60))), isTrue);
    });

    test('progress runs from 0 to 1', () {
      final timer = ExamTimer(startedAt: start, allowedSeconds: 100);
      expect(timer.progressAt(start), 0);
      expect(timer.progressAt(start.add(const Duration(seconds: 50))), closeTo(0.5, 0.001));
      expect(timer.progressAt(start.add(const Duration(seconds: 150))), 1);
    });

    test('extra time extends the deadline', () {
      final attempt = ExamAttempt(
        id: 'a',
        paperId: 'p',
        subjectId: 'maths_lit',
        paperTitle: 'Paper 1',
        mode: ExamMode.exam,
        startedAtMs: start.millisecondsSinceEpoch,
        durationMinutes: 180,
        totalMarks: 150,
        extraTimeMinutes: 15,
      );
      expect(attempt.totalSecondsAllowed, 195 * 60);
      final timer = ExamTimer(
        startedAt: start,
        allowedSeconds: attempt.totalSecondsAllowed,
      );
      expect(timer.remainingAt(start.add(const Duration(minutes: 181))), 14 * 60);
    });
  });

  group('Clock formatting', () {
    test('formats minutes and hours', () {
      expect(formatClockForTest(0), '00:00');
      expect(formatClockForTest(59), '00:59');
      expect(formatClockForTest(180 * 60), '3:00:00');
      expect(formatClockForTest(3661), '1:01:01');
    });
  });
}

String formatClockForTest(int seconds) {
  final h = seconds ~/ 3600;
  final m = (seconds % 3600) ~/ 60;
  final s = seconds % 60;
  if (h > 0) {
    return '$h:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }
  return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
}
