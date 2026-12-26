/// Study streak and daily goal maths. Days are kept as UTC calendar keys so
/// daylight saving or time-zone offsets can never shift a study day.
class StudyStreak {
  StudyStreak._();

  static DateTime dayKey(int timestampMs) {
    if (timestampMs <= 0) return DateTime.utc(1970);
    final d = DateTime.fromMillisecondsSinceEpoch(timestampMs);
    return DateTime.utc(d.year, d.month, d.day);
  }

  static Set<DateTime> distinctDays(Iterable<int> timestampsMs) =>
      timestampsMs.where((t) => t > 0).map(dayKey).toSet();

  /// Consecutive days with any activity, ending today or yesterday.
  /// Today may still be earned, so a streak survives until the day is over.
  static int currentStreak(Iterable<int> timestampsMs, {DateTime? now}) {
    final days = distinctDays(timestampsMs);
    if (days.isEmpty) return 0;
    final today = now ?? DateTime.now();
    var cursor = DateTime.utc(today.year, today.month, today.day);
    if (!days.contains(cursor)) {
      final yesterday = cursor.subtract(const Duration(days: 1));
      if (!days.contains(yesterday)) return 0;
      cursor = yesterday;
    }
    var streak = 0;
    while (days.contains(cursor)) {
      streak++;
      cursor = cursor.subtract(const Duration(days: 1));
    }
    return streak;
  }

  /// Number of activities on one calendar day.
  static int countOn(Iterable<int> timestampsMs, DateTime day) {
    final target = DateTime.utc(day.year, day.month, day.day);
    return timestampsMs.where((t) => t > 0 && dayKey(t) == target).length;
  }

  /// Longest run of consecutive study days, used for summaries.
  static int longestStreak(Iterable<int> timestampsMs) {
    final days = distinctDays(timestampsMs).toList()..sort();
    if (days.isEmpty) return 0;
    var best = 1;
    var run = 1;
    for (var i = 1; i < days.length; i++) {
      final gap = days[i].difference(days[i - 1]).inDays;
      if (gap == 1) {
        run++;
        if (run > best) best = run;
      } else {
        run = 1;
      }
    }
    return best;
  }
}
