import '../data/coach_models.dart';

/// Spaced repetition schedule for the wrong-answer revision bank.
///
/// A card starts on the 1-day step. Each correct review moves it on through
/// 1, 3, 7 and 14 days. A wrong review sends it back to 1 day.
class SpacedRepetition {
  SpacedRepetition._();

  static const List<int> intervals = [1, 3, 7, 14];

  /// An answer counts as correct when it earns at least half the marks.
  static const double passRatio = 0.5;

  static bool isCorrect(double awardedMarks, int marks) {
    if (marks <= 0) return awardedMarks > 0;
    return (awardedMarks / marks) >= passRatio;
  }

  /// Next interval after a review of a card whose current step is
  /// [currentIntervalDays]. A new card uses 0.
  static int nextIntervalDays({
    required int currentIntervalDays,
    required bool correct,
  }) {
    if (!correct) return intervals.first;
    for (final days in intervals) {
      if (days > currentIntervalDays) return days;
    }
    return intervals.last;
  }

  /// The calendar day of the next review (start of that day, local time).
  static DateTime nextReviewDate(
    DateTime now, {
    required int currentIntervalDays,
    required bool correct,
  }) {
    final days = nextIntervalDays(
      currentIntervalDays: currentIntervalDays,
      correct: correct,
    );
    final start = DateTime(now.year, now.month, now.day);
    return DateTime(start.year, start.month, start.day + days);
  }

  static int nextReviewAtMs(
    DateTime now, {
    required int currentIntervalDays,
    required bool correct,
  }) =>
      nextReviewDate(
        now,
        currentIntervalDays: currentIntervalDays,
        correct: correct,
      ).millisecondsSinceEpoch;

  static DateTime endOfDay(DateTime day) =>
      DateTime(day.year, day.month, day.day, 23, 59, 59, 999);

  static DateTime startOfDay(DateTime day) => DateTime(day.year, day.month, day.day);

  /// True when the card is due on or before the end of [now]'s day.
  static bool isDue(RevisionCard card, DateTime now) =>
      card.nextReviewAtMs <= endOfDay(now).millisecondsSinceEpoch;

  /// Full days until the next review. Negative values mean overdue.
  static int daysUntilReview(RevisionCard card, DateTime now) {
    final next = DateTime.fromMillisecondsSinceEpoch(card.nextReviewAtMs);
    final a = DateTime.utc(next.year, next.month, next.day);
    final b = DateTime.utc(now.year, now.month, now.day);
    return a.difference(b).inDays;
  }
}
