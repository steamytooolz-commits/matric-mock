import 'dart:convert';

import '../core/utils.dart';

enum QuestionType { mcq, shortAnswer, structured, essay, dataResponse }

QuestionType questionTypeFromString(String? raw) {
  switch ((raw ?? '').toLowerCase().replaceAll(' ', '_')) {
    case 'mcq':
    case 'multiple_choice':
      return QuestionType.mcq;
    case 'essay':
      return QuestionType.essay;
    case 'structured':
    case 'long':
      return QuestionType.structured;
    case 'data':
    case 'data_response':
    case 'dataresponse':
      return QuestionType.dataResponse;
    default:
      return QuestionType.shortAnswer;
  }
}

String questionTypeToWire(QuestionType type) {
  switch (type) {
    case QuestionType.mcq:
      return 'mcq';
    case QuestionType.shortAnswer:
      return 'short';
    case QuestionType.structured:
      return 'structured';
    case QuestionType.essay:
      return 'essay';
    case QuestionType.dataResponse:
      return 'data';
  }
}

String questionTypeLabel(QuestionType type) {
  switch (type) {
    case QuestionType.mcq:
      return 'Multiple choice';
    case QuestionType.shortAnswer:
      return 'Short answer';
    case QuestionType.structured:
      return 'Structured';
    case QuestionType.essay:
      return 'Essay';
    case QuestionType.dataResponse:
      return 'Data response';
  }
}

class MemoItem {
  const MemoItem({
    required this.answer,
    this.rubric = const [],
    this.cognitiveLevel = 'Application',
    this.topic = 'General',
  });

  final String answer;
  final List<String> rubric;
  final String cognitiveLevel;
  final String topic;

  Map<String, dynamic> toJson() => {
        'answer': answer,
        'rubric': rubric,
        'cognitiveLevel': cognitiveLevel,
        'topic': topic,
      };

  factory MemoItem.fromJson(dynamic raw) {
    if (raw is String) return MemoItem(answer: raw);
    final map = (raw as Map?)?.cast<String, dynamic>() ?? const {};
    return MemoItem(
      answer: (map['answer'] ?? map['memo'] ?? '').toString(),
      rubric: ((map['rubric'] ?? map['guideline'] ?? const []) as List)
          .map((e) => e.toString())
          .where((e) => e.trim().isNotEmpty)
          .toList(),
      cognitiveLevel: (map['cognitiveLevel'] ?? map['cognitive'] ?? 'Application').toString(),
      topic: (map['topic'] ?? 'General').toString(),
    );
  }
}

class QuestionItem {
  const QuestionItem({
    required this.id,
    required this.number,
    required this.prompt,
    required this.marks,
    required this.type,
    required this.memo,
    this.options = const [],
    this.correctIndex,
    this.table,
    this.imageAsset,
    this.timeGuideSeconds,
    this.sourceMemoText,
  });

  final String id;
  final String number;
  final String prompt;
  final int marks;
  final QuestionType type;
  final MemoItem memo;
  final List<String> options;
  final int? correctIndex;
  final List<List<String>>? table;
  final String? imageAsset;
  final int? timeGuideSeconds;

  /// Optional extra context shown only in the memo (e.g. a source text).
  final String? sourceMemoText;

  bool get isAutoMarkable => type == QuestionType.mcq;
  bool get needsLongAnswer => type == QuestionType.essay || type == QuestionType.structured;

  Map<String, dynamic> toJson() => {
        'id': id,
        'number': number,
        'prompt': prompt,
        'marks': marks,
        'type': questionTypeToWire(type),
        'options': options,
        'correctIndex': correctIndex,
        'table': table,
        'imageAsset': imageAsset,
        'timeGuideSeconds': timeGuideSeconds,
        'memo': memo.toJson(),
      };

  factory QuestionItem.fromJson(Map<String, dynamic> map, {int index = 0, String prefix = 'q'}) {
    final type = questionTypeFromString(map['type']?.toString());
    final options = ((map['options'] ?? const []) as List).map((e) => e.toString()).toList();
    var correctIndex = map['correctIndex'] is int ? map['correctIndex'] as int : null;
    if (correctIndex == null && map['correctIndex'] != null) {
      correctIndex = int.tryParse(map['correctIndex'].toString());
    }
    if (correctIndex != null && (correctIndex < 0 || correctIndex >= options.length)) {
      correctIndex = null;
    }
    List<List<String>>? table;
    final rawTable = map['table'];
    if (rawTable is List && rawTable.isNotEmpty) {
      table = rawTable
          .map<List<String>>((row) => (row as List).map((c) => c.toString()).toList())
          .toList();
    }
    return QuestionItem(
      id: (map['id'] ?? '$prefix-$index').toString(),
      number: (map['number'] ?? '${index + 1}').toString(),
      prompt: (map['prompt'] ?? map['question'] ?? map['text'] ?? '').toString(),
      marks: _asInt(map['marks'], 1),
      type: type,
      memo: MemoItem.fromJson(map['memo'] ?? map['markingGuideline']),
      options: options,
      correctIndex: correctIndex,
      table: table,
      imageAsset: map['imageAsset']?.toString(),
      timeGuideSeconds: map['timeGuideSeconds'] == null ? null : _asInt(map['timeGuideSeconds'], 0),
      sourceMemoText: map['sourceMemoText']?.toString(),
    );
  }

  QuestionItem copyWith({String? prompt, int? marks, List<String>? options, int? correctIndex}) {
    return QuestionItem(
      id: id,
      number: number,
      prompt: prompt ?? this.prompt,
      marks: marks ?? this.marks,
      type: type,
      memo: memo,
      options: options ?? this.options,
      correctIndex: correctIndex ?? this.correctIndex,
      table: table,
      imageAsset: imageAsset,
      timeGuideSeconds: timeGuideSeconds,
      sourceMemoText: sourceMemoText,
    );
  }
}

class PaperSection {
  const PaperSection({
    required this.id,
    required this.title,
    required this.instructions,
    this.questions = const [],
  });

  final String id;
  final String title;
  final String instructions;
  final List<QuestionItem> questions;

  int get marks => questions.fold(0, (sum, q) => sum + q.marks);

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'instructions': instructions,
        'marks': marks,
        'questions': questions.map((q) => q.toJson()).toList(),
      };

  factory PaperSection.fromJson(Map<String, dynamic> map, {int index = 0, String prefix = 's'}) {
    final rawQuestions = (map['questions'] ?? const []) as List;
    final questions = <QuestionItem>[];
    for (var i = 0; i < rawQuestions.length; i++) {
      final raw = rawQuestions[i];
      if (raw is Map) {
        questions.add(QuestionItem.fromJson(
          raw.cast<String, dynamic>(),
          index: i,
          prefix: '${map['id'] ?? '$prefix$index'}',
        ));
      }
    }
    return PaperSection(
      id: (map['id'] ?? '$prefix$index').toString(),
      title: (map['title'] ?? 'Section ${index + 1}').toString(),
      instructions: (map['instructions'] ?? '').toString(),
      questions: questions,
    );
  }
}

class ModerationIssue {
  const ModerationIssue({
    required this.severity,
    required this.category,
    required this.detail,
    this.suggestion = '',
  });

  final String severity; // critical, major, minor
  final String category;
  final String detail;
  final String suggestion;

  Map<String, dynamic> toJson() => {
        'severity': severity,
        'category': category,
        'detail': detail,
        'suggestion': suggestion,
      };

  factory ModerationIssue.fromJson(Map<String, dynamic> map) => ModerationIssue(
        severity: (map['severity'] ?? 'minor').toString(),
        category: (map['category'] ?? 'General').toString(),
        detail: (map['detail'] ?? map['description'] ?? '').toString(),
        suggestion: (map['suggestion'] ?? map['fix'] ?? '').toString(),
      );
}

class ModerationReport {
  const ModerationReport({
    required this.score,
    required this.approved,
    required this.summary,
    required this.issues,
    required this.model,
    required this.createdAtMs,
  });

  final int score; // 0-100
  final bool approved;
  final String summary;
  final List<ModerationIssue> issues;
  final String model;
  final int createdAtMs;

  Map<String, dynamic> toJson() => {
        'score': score,
        'approved': approved,
        'summary': summary,
        'issues': issues.map((i) => i.toJson()).toList(),
        'model': model,
        'createdAtMs': createdAtMs,
      };

  factory ModerationReport.fromJson(Map<String, dynamic> map) => ModerationReport(
        score: (map['score'] is num) ? (map['score'] as num).round() : 0,
        approved: map['approved'] == true,
        summary: (map['summary'] ?? '').toString(),
        issues: ((map['issues'] ?? const []) as List)
            .whereType<Map>()
            .map((e) => ModerationIssue.fromJson(e.cast<String, dynamic>()))
            .toList(),
        model: (map['model'] ?? '').toString(),
        createdAtMs: (map['createdAtMs'] is num)
            ? (map['createdAtMs'] as num).toLong()
            : DateTime.now().millisecondsSinceEpoch,
      );
}

extension NumLong on num {
  int toLong() => toInt();
}

class Paper {
  const Paper({
    required this.id,
    required this.subjectId,
    required this.paperNumber,
    required this.title,
    required this.year,
    required this.session,
    required this.difficulty,
    required this.durationMinutes,
    required this.totalMarks,
    required this.sections,
    this.isSample = false,
    this.status = 'draft',
    this.moderation,
    this.notes,
    this.createdAtMs = 0,
  });

  final String id;
  final String subjectId;
  final int paperNumber;
  final String title;
  final int year;
  final String session;
  final String difficulty;
  final int durationMinutes;
  final int totalMarks;
  final List<PaperSection> sections;
  final bool isSample;
  final String status; // draft, approved, needs_review
  final ModerationReport? moderation;
  final String? notes;
  final int createdAtMs;

  int get computedMarks => sections.fold(0, (sum, s) => sum + s.marks);

  int get questionCount => sections.fold(0, (sum, s) => sum + s.questions.length);

  bool get marksConsistent => computedMarks == totalMarks;

  bool get isApproved => status == 'approved';

  List<QuestionItem> get allQuestions =>
      sections.expand((s) => s.questions).toList(growable: false);

  Map<String, int> get cognitiveSpread {
    final spread = <String, int>{};
    for (final q in allQuestions) {
      final level = q.memo.cognitiveLevel.isEmpty ? 'Application' : q.memo.cognitiveLevel;
      spread[level] = (spread[level] ?? 0) + q.marks;
    }
    return spread;
  }

  Map<String, int> get topicSpread {
    final spread = <String, int>{};
    for (final q in allQuestions) {
      final topic = q.memo.topic.isEmpty ? 'General' : q.memo.topic;
      spread[topic] = (spread[topic] ?? 0) + q.marks;
    }
    return spread;
  }

  Paper copyWith({
    String? id,
    String? title,
    int? totalMarks,
    List<PaperSection>? sections,
    String? status,
    ModerationReport? moderation,
    String? notes,
  }) {
    return Paper(
      id: id ?? this.id,
      subjectId: subjectId,
      paperNumber: paperNumber,
      title: title ?? this.title,
      year: year,
      session: session,
      difficulty: difficulty,
      durationMinutes: durationMinutes,
      totalMarks: totalMarks ?? this.totalMarks,
      sections: sections ?? this.sections,
      isSample: isSample,
      status: status ?? this.status,
      moderation: moderation ?? this.moderation,
      notes: notes ?? this.notes,
      createdAtMs: createdAtMs,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'subjectId': subjectId,
        'paperNumber': paperNumber,
        'title': title,
        'year': year,
        'session': session,
        'difficulty': difficulty,
        'durationMinutes': durationMinutes,
        'totalMarks': totalMarks,
        'sections': sections.map((s) => s.toJson()).toList(),
        'isSample': isSample,
        'status': status,
        'moderation': moderation?.toJson(),
        'notes': notes,
        'createdAtMs': createdAtMs,
      };

  factory Paper.fromJson(Map<String, dynamic> map) {
    final rawSections = (map['sections'] ?? const []) as List;
    final sections = <PaperSection>[];
    for (var i = 0; i < rawSections.length; i++) {
      final raw = rawSections[i];
      if (raw is Map) {
        sections.add(PaperSection.fromJson(raw.cast<String, dynamic>(), index: i));
      }
    }
    return Paper(
      id: (map['id'] ?? AppUtils.newId('paper')).toString(),
      subjectId: (map['subjectId'] ?? map['subject'] ?? '').toString(),
      paperNumber: _asInt(map['paperNumber'], 1),
      title: (map['title'] ?? 'Paper').toString(),
      year: _asInt(map['year'], DateTime.now().year),
      session: (map['session'] ?? 'November').toString(),
      difficulty: (map['difficulty'] ?? 'Standard').toString(),
      durationMinutes: _asInt(map['durationMinutes'], 180),
      totalMarks: _asInt(map['totalMarks'], sections.fold(0, (s, x) => s + x.marks)),
      sections: sections,
      isSample: map['isSample'] == true,
      status: (map['status'] ?? 'draft').toString(),
      moderation: map['moderation'] is Map
          ? ModerationReport.fromJson((map['moderation'] as Map).cast<String, dynamic>())
          : null,
      notes: map['notes']?.toString(),
      createdAtMs: _asInt(map['createdAtMs'], 0),
    );
  }

  String encode() => jsonEncode(toJson());

  factory Paper.decode(String source) => Paper.fromJson(
        jsonDecode(source) as Map<String, dynamic>,
      );
}

class AnswerRecord {
  const AnswerRecord({
    this.text = '',
    this.selectedIndex,
    this.awardedMarks,
    this.feedback = '',
    this.aiMarked = false,
    this.manuallyMarked = false,
  });

  final String text;
  final int? selectedIndex;
  final double? awardedMarks;
  final String feedback;
  final bool aiMarked;
  final bool manuallyMarked;

  bool get isAnswered =>
      text.trim().isNotEmpty || selectedIndex != null || (awardedMarks != null && manuallyMarked);

  AnswerRecord copyWith({
    String? text,
    int? selectedIndex,
    double? awardedMarks,
    String? feedback,
    bool? aiMarked,
    bool? manuallyMarked,
    bool clearMarks = false,
  }) {
    return AnswerRecord(
      text: text ?? this.text,
      selectedIndex: selectedIndex ?? this.selectedIndex,
      awardedMarks: clearMarks ? null : (awardedMarks ?? this.awardedMarks),
      feedback: feedback ?? this.feedback,
      aiMarked: aiMarked ?? this.aiMarked,
      manuallyMarked: manuallyMarked ?? this.manuallyMarked,
    );
  }

  Map<String, dynamic> toJson() => {
        'text': text,
        'selectedIndex': selectedIndex,
        'awardedMarks': awardedMarks,
        'feedback': feedback,
        'aiMarked': aiMarked,
        'manuallyMarked': manuallyMarked,
      };

  factory AnswerRecord.fromJson(Map<String, dynamic> map) => AnswerRecord(
        text: (map['text'] ?? '').toString(),
        selectedIndex: map['selectedIndex'] is num ? (map['selectedIndex'] as num).toInt() : null,
        awardedMarks: map['awardedMarks'] is num ? (map['awardedMarks'] as num).toDouble() : null,
        feedback: (map['feedback'] ?? '').toString(),
        aiMarked: map['aiMarked'] == true,
        manuallyMarked: map['manuallyMarked'] == true,
      );
}

enum ExamMode { exam, practice }

class ExamAttempt {
  ExamAttempt({
    required this.id,
    required this.paperId,
    required this.subjectId,
    required this.paperTitle,
    required this.mode,
    required this.startedAtMs,
    required this.durationMinutes,
    required this.totalMarks,
    this.extraTimeMinutes = 0,
    Map<String, AnswerRecord>? answers,
    Set<String>? flagged,
    this.submitted = false,
    this.submittedAtMs,
    this.score,
    this.timeUsedSeconds = 0,
    this.integrity,
    this.aiMarked = false,
    this.lastSavedAtMs,
  })  : answers = answers ?? {},
        flagged = flagged ?? {};

  final String id;
  final String paperId;
  final String subjectId;
  final String paperTitle;
  final ExamMode mode;
  final int startedAtMs;
  final int durationMinutes;
  final int totalMarks;
  final int extraTimeMinutes;
  final Map<String, AnswerRecord> answers;
  final Set<String> flagged;
  bool submitted;
  int? submittedAtMs;
  double? score;
  int timeUsedSeconds;
  IntegrityReport? integrity;
  bool aiMarked;
  int? lastSavedAtMs;

  int get totalSecondsAllowed => (durationMinutes + extraTimeMinutes) * 60;

  double get percentage {
    if (totalMarks <= 0) return 0;
    return ((score ?? 0) / totalMarks) * 100;
  }

  int get answeredCount => answers.values.where((a) => a.isAnswered).length;

  Map<String, dynamic> toJson() => {
        'id': id,
        'paperId': paperId,
        'subjectId': subjectId,
        'paperTitle': paperTitle,
        'mode': mode == ExamMode.exam ? 'exam' : 'practice',
        'startedAtMs': startedAtMs,
        'durationMinutes': durationMinutes,
        'totalMarks': totalMarks,
        'extraTimeMinutes': extraTimeMinutes,
        'answers': answers.map((k, v) => MapEntry(k, v.toJson())),
        'flagged': flagged.toList(),
        'submitted': submitted,
        'submittedAtMs': submittedAtMs,
        'score': score,
        'timeUsedSeconds': timeUsedSeconds,
        'integrity': integrity?.toJson(),
        'aiMarked': aiMarked,
        'lastSavedAtMs': lastSavedAtMs,
      };

  factory ExamAttempt.fromJson(Map<String, dynamic> map) {
    final rawAnswers = (map['answers'] as Map?)?.cast<String, dynamic>() ?? const {};
    return ExamAttempt(
      id: (map['id'] ?? AppUtils.newId('attempt')).toString(),
      paperId: (map['paperId'] ?? '').toString(),
      subjectId: (map['subjectId'] ?? '').toString(),
      paperTitle: (map['paperTitle'] ?? '').toString(),
      mode: (map['mode'] == 'practice') ? ExamMode.practice : ExamMode.exam,
      startedAtMs: _asInt(map['startedAtMs'], 0),
      durationMinutes: _asInt(map['durationMinutes'], 0),
      totalMarks: _asInt(map['totalMarks'], 0),
      extraTimeMinutes: _asInt(map['extraTimeMinutes'], 0),
      answers: rawAnswers.map(
        (k, v) => MapEntry(k, AnswerRecord.fromJson((v as Map).cast<String, dynamic>())),
      ),
      flagged: ((map['flagged'] ?? const []) as List).map((e) => e.toString()).toSet(),
      submitted: map['submitted'] == true,
      submittedAtMs: map['submittedAtMs'] is num ? (map['submittedAtMs'] as num).toInt() : null,
      score: map['score'] is num ? (map['score'] as num).toDouble() : null,
      timeUsedSeconds: _asInt(map['timeUsedSeconds'], 0),
      integrity: map['integrity'] is Map
          ? IntegrityReport.fromJson((map['integrity'] as Map).cast<String, dynamic>())
          : null,
      aiMarked: map['aiMarked'] == true,
      lastSavedAtMs: map['lastSavedAtMs'] is num ? (map['lastSavedAtMs'] as num).toInt() : null,
    );
  }

  String encode() => jsonEncode(toJson());

  factory ExamAttempt.decode(String source) =>
      ExamAttempt.fromJson(jsonDecode(source) as Map<String, dynamic>);
}

class ProctorEvent {
  const ProctorEvent({
    this.id,
    required this.attemptId,
    required this.timestampMs,
    required this.type,
    required this.severity,
    required this.detail,
    required this.riskDelta,
  });

  final int? id;
  final String attemptId;
  final int timestampMs;
  final String type;
  final String severity; // info, low, medium, high, critical
  final String detail;
  final double riskDelta;

  Map<String, dynamic> toJson() => {
        'id': id,
        'attemptId': attemptId,
        'timestampMs': timestampMs,
        'type': type,
        'severity': severity,
        'detail': detail,
        'riskDelta': riskDelta,
      };

  factory ProctorEvent.fromJson(Map<String, dynamic> map) => ProctorEvent(
        id: map['id'] is num ? (map['id'] as num).toInt() : null,
        attemptId: (map['attemptId'] ?? '').toString(),
        timestampMs: _asInt(map['timestampMs'], 0),
        type: (map['type'] ?? 'unknown').toString(),
        severity: (map['severity'] ?? 'info').toString(),
        detail: (map['detail'] ?? '').toString(),
        riskDelta: map['riskDelta'] is num ? (map['riskDelta'] as num).toDouble() : 0,
      );
}

class IntegrityReport {
  const IntegrityReport({
    required this.attemptId,
    required this.riskScore,
    required this.rating,
    required this.summary,
    required this.events,
    required this.autoSubmitted,
    required this.generatedAtMs,
    this.warningsIssued = 0,
  });

  final String attemptId;
  final double riskScore;
  final String rating; // clean, low, moderate, high, critical
  final String summary;
  final List<ProctorEvent> events;
  final bool autoSubmitted;
  final int generatedAtMs;
  final int warningsIssued;

  Map<String, dynamic> toJson() => {
        'attemptId': attemptId,
        'riskScore': riskScore,
        'rating': rating,
        'summary': summary,
        'events': events.map((e) => e.toJson()).toList(),
        'autoSubmitted': autoSubmitted,
        'generatedAtMs': generatedAtMs,
        'warningsIssued': warningsIssued,
      };

  factory IntegrityReport.fromJson(Map<String, dynamic> map) => IntegrityReport(
        attemptId: (map['attemptId'] ?? '').toString(),
        riskScore: map['riskScore'] is num ? (map['riskScore'] as num).toDouble() : 0,
        rating: (map['rating'] ?? 'clean').toString(),
        summary: (map['summary'] ?? '').toString(),
        events: ((map['events'] ?? const []) as List)
            .whereType<Map>()
            .map((e) => ProctorEvent.fromJson(e.cast<String, dynamic>()))
            .toList(),
        autoSubmitted: map['autoSubmitted'] == true,
        generatedAtMs: _asInt(map['generatedAtMs'], 0),
        warningsIssued: _asInt(map['warningsIssued'], 0),
      );
}

int _asInt(dynamic value, int fallback) {
  if (value is int) return value;
  if (value is num) return value.round();
  if (value is String) return int.tryParse(value.trim()) ?? fallback;
  return fallback;
}
