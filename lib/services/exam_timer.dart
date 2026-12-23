/// Pure exam countdown maths, so the timer logic can be unit tested.
class ExamTimer {
  ExamTimer({required this.startedAt, required this.allowedSeconds});

  final DateTime startedAt;
  final int allowedSeconds;

  DateTime get deadline => startedAt.add(Duration(seconds: allowedSeconds));

  int remainingAt(DateTime now) {
    final seconds = deadline.difference(now).inSeconds;
    return seconds < 0 ? 0 : seconds;
  }

  bool expiredAt(DateTime now) => !now.isBefore(deadline);

  int usedAt(DateTime now) {
    final used = allowedSeconds - remainingAt(now);
    return used.clamp(0, allowedSeconds);
  }

  double progressAt(DateTime now) {
    if (allowedSeconds <= 0) return 0;
    return (usedAt(now) / allowedSeconds).clamp(0.0, 1.0);
  }
}
