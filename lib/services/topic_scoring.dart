import '../data/coach_models.dart';
import '../data/models.dart';

/// Topic tagging and scoring. Every question carries a topic in its memo.
/// After marking, the marks per topic are grouped and stored for the attempt.
class TopicScoring {
  TopicScoring._();

  static const String fallbackTopic = 'General';

  static String topicOf(QuestionItem q) {
    final topic = q.memo.topic.trim();
    return topic.isEmpty ? fallbackTopic : topic;
  }

  /// Topic scores for one marked attempt. A question without an answer record
  /// counts as 0 marks, so the stored scores cover the whole paper.
  static List<TopicResult> resultsForQuestions({
    required String attemptId,
    required String subjectId,
    required Iterable<QuestionItem> questions,
    required Map<String, AnswerRecord> answers,
    int? createdAtMs,
  }) {
    final stamp = createdAtMs ?? DateTime.now().millisecondsSinceEpoch;
    final awardedByTopic = <String, double>{};
    final totalByTopic = <String, int>{};
    for (final q in questions) {
      final topic = topicOf(q);
      final awarded = answers[q.id]?.awardedMarks ?? 0;
      awardedByTopic[topic] = (awardedByTopic[topic] ?? 0) + awarded;
      totalByTopic[topic] = (totalByTopic[topic] ?? 0) + q.marks;
    }
    return totalByTopic.entries
        .map((e) => TopicResult(
              attemptId: attemptId,
              subjectId: subjectId,
              topic: e.key,
              awarded: awardedByTopic[e.key] ?? 0,
              total: e.value,
              createdAtMs: stamp,
            ))
        .toList();
  }

  /// Questions scored wrong or partly wrong (including skipped questions).
  static List<QuestionItem> wrongQuestions({
    required Iterable<QuestionItem> questions,
    required Map<String, AnswerRecord> answers,
  }) {
    final wrong = <QuestionItem>[];
    for (final q in questions) {
      final awarded = answers[q.id]?.awardedMarks ?? 0;
      if (awarded < q.marks) wrong.add(q);
    }
    return wrong;
  }

  /// Aggregates stored topic results into weak-area rows, lowest score first.
  static List<TopicPerformance> aggregate(
    Iterable<TopicResult> results, {
    String? subjectId,
  }) {
    final attempts = <String, Set<String>>{};
    final awarded = <String, double>{};
    final total = <String, int>{};
    final meta = <String, TopicResult>{};
    for (final r in results) {
      if (subjectId != null && r.subjectId != subjectId) continue;
      final key = '${r.subjectId}|${r.topic}';
      meta[key] = r;
      attempts.putIfAbsent(key, () => <String>{}).add(r.attemptId);
      awarded[key] = (awarded[key] ?? 0) + r.awarded;
      total[key] = (total[key] ?? 0) + r.total;
    }
    final rows = meta.entries
        .map((e) => TopicPerformance(
              subjectId: e.value.subjectId,
              topic: e.value.topic,
              attempts: attempts[e.key]!.length,
              awarded: awarded[e.key] ?? 0,
              total: total[e.key] ?? 0,
            ))
        .where((row) => row.total > 0)
        .toList();
    rows.sort((a, b) {
      final byScore = a.percentage.compareTo(b.percentage);
      if (byScore != 0) return byScore;
      final byWeight = b.total.compareTo(a.total);
      if (byWeight != 0) return byWeight;
      return a.topic.compareTo(b.topic);
    });
    return rows;
  }
}
