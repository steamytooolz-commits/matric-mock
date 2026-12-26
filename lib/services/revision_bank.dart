import '../core/utils.dart';
import '../data/coach_models.dart';
import '../data/database.dart';
import '../data/models.dart';
import 'spaced_repetition.dart';
import 'topic_scoring.dart';

/// Moves wrong and partly wrong answers from marked papers into the revision
/// bank. Cards keep their schedule when the same attempt is marked again.
class RevisionBank {
  RevisionBank._();

  /// Full model answer for a revision card, including the memo tick list.
  static String modelAnswerFor(QuestionItem q) {
    final base = q.memo.answer.trim();
    if (q.memo.rubric.isEmpty) return base;
    final ticks = q.memo.rubric
        .map((t) => t.trim())
        .where((t) => t.isNotEmpty)
        .map((t) => '- $t')
        .join('\n');
    if (ticks.isEmpty) return base;
    return '$base\n\nMarking points:\n$ticks';
  }

  /// Adds every wrong or partly wrong question to the bank with a review date
  /// one day ahead. Fully correct questions remove an auto-added card that
  /// the learner has not reviewed yet.
  static Future<void> syncAfterMarking({
    required AppDatabase db,
    required String attemptId,
    required String subjectId,
    required Iterable<QuestionItem> questions,
    required Map<String, AnswerRecord> answers,
    DateTime? now,
  }) async {
    final stamp = now ?? DateTime.now();
    for (final q in questions) {
      final awarded = answers[q.id]?.awardedMarks ?? 0;
      final wrong = awarded < q.marks;
      final existing = await db.revisionCardBySource(attemptId, q.id);
      if (wrong) {
        if (existing != null) continue;
        await db.saveRevisionCard(RevisionCard(
          id: AppUtils.newId('rev'),
          subjectId: subjectId,
          topic: TopicScoring.topicOf(q),
          questionText: q.prompt,
          modelAnswer: modelAnswerFor(q),
          marks: q.marks,
          sourceAttemptId: attemptId,
          sourceQuestionId: q.id,
          createdAtMs: stamp.millisecondsSinceEpoch,
          nextReviewAtMs: SpacedRepetition.nextReviewAtMs(
            stamp,
            currentIntervalDays: 0,
            correct: false,
          ),
          intervalDays: SpacedRepetition.intervals.first,
        ));
      } else if (existing != null && existing.reviews == 0) {
        await db.deleteRevisionCard(existing.id);
      }
    }
  }
}
