/// Data models for the study coach: topic scores, revision cards and the
/// study activity log. All of them are stored in the local SQLite database.
library;

/// The topic score of one attempt for one topic.
class TopicResult {
  const TopicResult({
    required this.attemptId,
    required this.subjectId,
    required this.topic,
    required this.awarded,
    required this.total,
    required this.createdAtMs,
  });

  final String attemptId;
  final String subjectId;
  final String topic;
  final double awarded;
  final int total;
  final int createdAtMs;

  double get percentage => total <= 0 ? 0 : (awarded / total) * 100;

  Map<String, dynamic> toJson() => {
        'attemptId': attemptId,
        'subjectId': subjectId,
        'topic': topic,
        'awarded': awarded,
        'total': total,
        'createdAtMs': createdAtMs,
      };

  factory TopicResult.fromJson(Map<String, dynamic> map) => TopicResult(
        attemptId: (map['attemptId'] ?? '').toString(),
        subjectId: (map['subjectId'] ?? '').toString(),
        topic: (map['topic'] ?? 'General').toString(),
        awarded: (map['awarded'] as num?)?.toDouble() ?? 0,
        total: (map['total'] as num?)?.round() ?? 0,
        createdAtMs: (map['createdAtMs'] as num?)?.round() ?? 0,
      );
}

/// One topic aggregated across many attempts. Used by the weak-areas page.
class TopicPerformance {
  const TopicPerformance({
    required this.subjectId,
    required this.topic,
    required this.attempts,
    required this.awarded,
    required this.total,
  });

  final String subjectId;
  final String topic;
  final int attempts;
  final double awarded;
  final int total;

  double get percentage => total <= 0 ? 0 : (awarded / total) * 100;
}

/// A question in the wrong-answer revision bank.
class RevisionCard {
  const RevisionCard({
    required this.id,
    required this.subjectId,
    required this.topic,
    required this.questionText,
    required this.modelAnswer,
    this.marks = 3,
    this.sourceAttemptId,
    this.sourceQuestionId,
    required this.createdAtMs,
    required this.nextReviewAtMs,
    this.intervalDays = 0,
    this.reviews = 0,
    this.correctCount = 0,
    this.lastReviewedAtMs,
  });

  final String id;
  final String subjectId;
  final String topic;
  final String questionText;
  final String modelAnswer;
  final int marks;
  final String? sourceAttemptId;
  final String? sourceQuestionId;
  final int createdAtMs;
  final int nextReviewAtMs;
  final int intervalDays;
  final int reviews;
  final int correctCount;
  final int? lastReviewedAtMs;

  RevisionCard copyWith({
    String? topic,
    String? questionText,
    String? modelAnswer,
    int? marks,
    int? nextReviewAtMs,
    int? intervalDays,
    int? reviews,
    int? correctCount,
    int? lastReviewedAtMs,
  }) {
    return RevisionCard(
      id: id,
      subjectId: subjectId,
      topic: topic ?? this.topic,
      questionText: questionText ?? this.questionText,
      modelAnswer: modelAnswer ?? this.modelAnswer,
      marks: marks ?? this.marks,
      sourceAttemptId: sourceAttemptId,
      sourceQuestionId: sourceQuestionId,
      createdAtMs: createdAtMs,
      nextReviewAtMs: nextReviewAtMs ?? this.nextReviewAtMs,
      intervalDays: intervalDays ?? this.intervalDays,
      reviews: reviews ?? this.reviews,
      correctCount: correctCount ?? this.correctCount,
      lastReviewedAtMs: lastReviewedAtMs ?? this.lastReviewedAtMs,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'subjectId': subjectId,
        'topic': topic,
        'questionText': questionText,
        'modelAnswer': modelAnswer,
        'marks': marks,
        'sourceAttemptId': sourceAttemptId,
        'sourceQuestionId': sourceQuestionId,
        'createdAtMs': createdAtMs,
        'nextReviewAtMs': nextReviewAtMs,
        'intervalDays': intervalDays,
        'reviews': reviews,
        'correctCount': correctCount,
        'lastReviewedAtMs': lastReviewedAtMs,
      };

  factory RevisionCard.fromJson(Map<String, dynamic> map) => RevisionCard(
        id: (map['id'] ?? '').toString(),
        subjectId: (map['subjectId'] ?? '').toString(),
        topic: (map['topic'] ?? 'General').toString(),
        questionText: (map['questionText'] ?? '').toString(),
        modelAnswer: (map['modelAnswer'] ?? '').toString(),
        marks: (map['marks'] as num?)?.round() ?? 3,
        sourceAttemptId: map['sourceAttemptId']?.toString(),
        sourceQuestionId: map['sourceQuestionId']?.toString(),
        createdAtMs: (map['createdAtMs'] as num?)?.round() ?? 0,
        nextReviewAtMs: (map['nextReviewAtMs'] as num?)?.round() ?? 0,
        intervalDays: (map['intervalDays'] as num?)?.round() ?? 0,
        reviews: (map['reviews'] as num?)?.round() ?? 0,
        correctCount: (map['correctCount'] as num?)?.round() ?? 0,
        lastReviewedAtMs: (map['lastReviewedAtMs'] as num?)?.round(),
      );
}

/// One study activity that keeps the streak and daily goal alive.
class ActivityRecord {
  const ActivityRecord({
    required this.id,
    required this.kind,
    required this.timestampMs,
    this.subjectId,
    this.attemptId,
  });

  final String id;
  final String kind; // exam, practice, revision
  final int timestampMs;
  final String? subjectId;
  final String? attemptId;

  String get label {
    switch (kind) {
      case 'exam':
        return 'Mock exam';
      case 'practice':
        return 'Practice';
      case 'revision':
        return 'Revision';
      default:
        return kind;
    }
  }
}
