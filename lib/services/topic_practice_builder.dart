import 'dart:math';

import '../data/caps_data.dart';
import '../data/models.dart';
import '../data/paper_validator.dart';
import '../data/sample_papers.dart';
import 'topic_scoring.dart';

/// Builds a short practice paper with no AI key, using the topic-tagged
/// questions in the built-in sample papers. The paper is checked with the
/// same validator and format rules as a normal paper (practice mode).
class TopicPracticeBuilder {
  TopicPracticeBuilder._();

  static const int defaultTargetMarks = 30;

  /// Picks the official paper that best matches a topic (English has papers
  /// for language, literature and writing; the other subjects use Paper 1).
  static int paperNumberForTopic(SubjectSpec subject, String topic) {
    if (subject.id != 'english') return 1;
    final t = topic.trim().toLowerCase();
    const literature = {'poetry', 'novel', 'drama'};
    const writing = {'essay writing', 'transactional writing'};
    if (literature.contains(t)) return 2;
    if (writing.contains(t)) return 3;
    return 1;
  }

  static bool _allowed(QuestionItem q, PaperFormatRules? rules) {
    if (rules == null) return true;
    if (!rules.allowsType(q.type)) return false;
    if (rules.bannedFormats.contains('table') && q.table != null && q.table!.isNotEmpty) {
      return false;
    }
    if (rules.bannedFormats.contains('matching') && q.prompt.toLowerCase().contains('match')) {
      return false;
    }
    return true;
  }

  /// Returns null when the samples hold no usable questions for the topics.
  static Paper? buildFromSamples({
    required SubjectSpec subject,
    required PaperSpec spec,
    required List<String> topics,
    int targetMarks = defaultTargetMarks,
    Iterable<Paper>? samplePapers,
    DateTime? now,
  }) {
    final wanted = topics
        .map((t) => t.trim().toLowerCase())
        .where((t) => t.isNotEmpty)
        .toSet();
    if (wanted.isEmpty) return null;
    final rules = CapsData.paperFormatRules(subject.id, spec.number);
    final pool = <QuestionItem>[];
    final seen = <String>{};
    for (final paper in (samplePapers ?? buildSamplePapers()).where((p) => p.subjectId == subject.id)) {
      for (final q in paper.allQuestions) {
        if (!wanted.contains(TopicScoring.topicOf(q).toLowerCase())) continue;
        if (!_allowed(q, rules)) continue;
        final key = '${q.prompt.trim().toLowerCase()}|${q.marks}';
        if (!seen.add(key)) continue;
        pool.add(q);
      }
    }
    if (pool.isEmpty) return null;

    // Take a mix of questions up to the target mark total.
    final perTopic = <String, int>{};
    final picked = <QuestionItem>[];
    var marks = 0;
    for (final q in pool) {
      final topic = TopicScoring.topicOf(q).toLowerCase();
      if ((perTopic[topic] ?? 0) >= 6) continue;
      if (picked.isNotEmpty && marks >= 15 && marks + q.marks > targetMarks) break;
      picked.add(q);
      perTopic[topic] = (perTopic[topic] ?? 0) + 1;
      marks += q.marks;
      if (marks >= targetMarks) break;
    }
    if (picked.isEmpty) return null;

    final stamp = now ?? DateTime.now();
    final baseId = 'tp-${subject.id}-${stamp.microsecondsSinceEpoch}';
    final questions = <QuestionItem>[];
    for (var i = 0; i < picked.length; i++) {
      final q = picked[i];
      questions.add(QuestionItem(
        id: '$baseId-${i + 1}',
        number: '1.${i + 1}',
        prompt: q.prompt,
        marks: q.marks,
        type: q.type,
        memo: q.memo,
        options: q.options,
        correctIndex: q.correctIndex,
        table: q.table,
        imageAsset: q.imageAsset,
        timeGuideSeconds: q.timeGuideSeconds,
        sourceMemoText: q.sourceMemoText,
      ));
    }
    final total = questions.fold<int>(0, (sum, q) => sum + q.marks);
    final topicLabel = topics
        .map((t) => t.trim())
        .where((t) => t.isNotEmpty)
        .join(', ');
    final paper = Paper(
      id: 'practice-$baseId',
      subjectId: subject.id,
      paperNumber: spec.number,
      title: '${subject.shortName} practice: $topicLabel',
      year: stamp.year,
      session: 'Practice',
      difficulty: 'Practice',
      durationMinutes: max(10, (total * 1.5).round()),
      totalMarks: total,
      sections: [
        PaperSection(
          id: '$baseId-section',
          title: 'Practice: $topicLabel',
          instructions: 'Short practice paper on the chosen topics only. Answer all questions.',
          questions: questions,
        ),
      ],
      status: 'approved',
      notes: 'Practice paper built from the built-in sample questions for: $topicLabel.',
      createdAtMs: stamp.millisecondsSinceEpoch,
    );
    final result = PaperValidator.validatePractice(paper, spec, onlyTopics: topics);
    if (!result.isValid) return null;
    return paper;
  }
}
