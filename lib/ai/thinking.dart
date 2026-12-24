import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../core/utils.dart';
import '../data/caps_data.dart';
import '../data/models.dart';
import '../data/paper_validator.dart';

/// Stages of an AI run. The order matches the order the setter and reviewer
/// pass through them.
enum GenStage {
  queued,
  planning,
  writing,
  checkingMarks,
  reviewing,
  fixing,
  marking,
  finalising,
  done,
  stopped,
}

extension GenStageLabel on GenStage {
  String get label {
    switch (this) {
      case GenStage.queued:
        return 'Starting';
      case GenStage.planning:
        return 'Planning the paper';
      case GenStage.writing:
        return 'Writing questions and memo';
      case GenStage.checkingMarks:
        return 'Checking marks and structure';
      case GenStage.reviewing:
        return 'Moderator review';
      case GenStage.fixing:
        return 'Fixing issues';
      case GenStage.marking:
        return 'Marking answers';
      case GenStage.finalising:
        return 'Finishing';
      case GenStage.done:
        return 'Done';
      case GenStage.stopped:
        return 'Stopped';
    }
  }

  String get short {
    switch (this) {
      case GenStage.checkingMarks:
        return 'Marks';
      case GenStage.reviewing:
        return 'Review';
      case GenStage.marking:
        return 'Marking';
      default:
        return label;
    }
  }
}

class StageSpan {
  const StageSpan({
    required this.stage,
    required this.label,
    required this.startedAtMs,
    this.endedAtMs,
    this.note,
  });

  final GenStage stage;
  final String label;
  final int startedAtMs;
  final int? endedAtMs;
  final String? note;

  int durationMs([int? nowMs]) => (endedAtMs ?? (nowMs ?? DateTime.now().millisecondsSinceEpoch)) - startedAtMs;

  StageSpan copyWith({int? endedAtMs, String? note}) => StageSpan(
        stage: stage,
        label: label,
        startedAtMs: startedAtMs,
        endedAtMs: endedAtMs ?? this.endedAtMs,
        note: note ?? this.note,
      );

  Map<String, dynamic> toJson() => {
        'stage': stage.name,
        'label': label,
        'startedAtMs': startedAtMs,
        'endedAtMs': endedAtMs,
        'note': note,
      };

  factory StageSpan.fromJson(Map<String, dynamic> map) => StageSpan(
        stage: GenStage.values.firstWhere(
          (s) => s.name == map['stage'],
          orElse: () => GenStage.queued,
        ),
        label: (map['label'] ?? '').toString(),
        startedAtMs: (map['startedAtMs'] as num?)?.toInt() ?? 0,
        endedAtMs: (map['endedAtMs'] as num?)?.toInt(),
        note: map['note']?.toString(),
      );
}

/// One pass/fail check shown on the thinking review screen.
class GenCheck {
  const GenCheck({
    required this.name,
    required this.passed,
    this.detail = '',
    this.kind = 'quality',
  });

  final String name;
  final bool passed;
  final String detail;
  final String kind; // markTotal, caps, structure, memo, quality

  Map<String, dynamic> toJson() => {
        'name': name,
        'passed': passed,
        'detail': detail,
        'kind': kind,
      };

  factory GenCheck.fromJson(Map<String, dynamic> map) => GenCheck(
        name: (map['name'] ?? '').toString(),
        passed: map['passed'] == true,
        detail: (map['detail'] ?? '').toString(),
        kind: (map['kind'] ?? 'quality').toString(),
      );
}

/// A hard deadline for one AI run. The setter and reviewer share it.
class AiBudget {
  AiBudget({required this.startedAt, required this.minutes});

  final DateTime startedAt;
  final int minutes;

  Duration get duration => Duration(minutes: minutes);

  DateTime get deadline => startedAt.add(duration);

  Duration remainingAt(DateTime now) {
    final left = deadline.difference(now);
    return left.isNegative ? Duration.zero : left;
  }

  int remainingSecondsAt(DateTime now) => remainingAt(now).inSeconds;

  bool expiredAt(DateTime now) => !now.isBefore(deadline);

  double progressAt(DateTime now) {
    if (minutes <= 0) return 1;
    final used = now.difference(startedAt).inMilliseconds;
    return (used / duration.inMilliseconds).clamp(0.0, 1.0);
  }
}

enum GenerationStatus { running, complete, partial, failed, stopped }

GenerationStatus generationStatusFrom(String? raw) => GenerationStatus.values
    .firstWhere((s) => s.name == raw, orElse: () => GenerationStatus.running);

/// Everything that happened during one AI run, saved in SQLite.
class GenerationLog {
  const GenerationLog({
    required this.id,
    required this.kind,
    required this.subjectId,
    required this.subjectName,
    required this.paperNumber,
    required this.paperTitle,
    required this.model,
    required this.budgetMinutes,
    required this.startedAtMs,
    this.finishedAtMs = 0,
    this.status = GenerationStatus.running,
    this.summary = '',
    this.reasoningSummary = '',
    this.reasoningFromProvider = false,
    this.promptTokens = 0,
    this.completionTokens = 0,
    this.requests = 0,
    this.retries = 0,
    this.attempts = 1,
    this.requestTimeoutSeconds = 150,
    this.reviewerModel = '',
    this.repairs = const [],
    this.stages = const [],
    this.checks = const [],
    this.paperId,
    this.approved,
    this.moderationScore,
    this.partialNote = '',
    this.error = '',
    this.liveExcerpt = '',
    this.webSearches = const [],
  });

  final String id;
  final String kind; // generate, review, mark
  final String subjectId;
  final String subjectName;
  final int paperNumber;
  final String paperTitle;
  final String model;
  final String reviewerModel;
  final int budgetMinutes;
  final int requestTimeoutSeconds;
  final int startedAtMs;
  final int finishedAtMs;
  final GenerationStatus status;
  final String summary;
  final String reasoningSummary;
  final bool reasoningFromProvider;
  final int promptTokens;
  final int completionTokens;
  final int requests;
  final int retries;
  final int attempts;
  final List<String> repairs;
  final List<StageSpan> stages;
  final List<GenCheck> checks;
  final String? paperId;
  final bool? approved;
  final int? moderationScore;
  final String partialNote;
  final String error;
  final String liveExcerpt;
  final List<String> webSearches;

  int get elapsedSeconds =>
      finishedAtMs <= 0 ? 0 : ((finishedAtMs - startedAtMs) / 1000).round();

  int get totalTokens => promptTokens + completionTokens;

  bool get finished => status != GenerationStatus.running;

  bool get allChecksPass => checks.isNotEmpty && checks.every((c) => c.passed);

  String get statusLabel {
    switch (status) {
      case GenerationStatus.running:
        return 'Running';
      case GenerationStatus.complete:
        return 'Complete';
      case GenerationStatus.partial:
        return 'Partial';
      case GenerationStatus.failed:
        return 'Failed';
      case GenerationStatus.stopped:
        final deadlineMs = startedAtMs + budgetMinutes * 60000;
        final usedBudget = finishedAtMs > 0 && finishedAtMs >= deadlineMs;
        if (usedBudget) return 'Stopped at the time budget';
        final note = partialNote.toLowerCase();
        final err = error.toLowerCase();
        if (note.contains('output') || err.contains('output')) {
          return 'Stopped: model ran out of output space';
        }
        return 'Stopped: paper incomplete';
    }
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'kind': kind,
        'subjectId': subjectId,
        'subjectName': subjectName,
        'paperNumber': paperNumber,
        'paperTitle': paperTitle,
        'model': model,
        'reviewerModel': reviewerModel,
        'budgetMinutes': budgetMinutes,
        'requestTimeoutSeconds': requestTimeoutSeconds,
        'startedAtMs': startedAtMs,
        'finishedAtMs': finishedAtMs,
        'status': status.name,
        'summary': summary,
        'reasoningSummary': reasoningSummary,
        'reasoningFromProvider': reasoningFromProvider,
        'promptTokens': promptTokens,
        'completionTokens': completionTokens,
        'requests': requests,
        'retries': retries,
        'attempts': attempts,
        'repairs': repairs,
        'stages': stages.map((s) => s.toJson()).toList(),
        'checks': checks.map((c) => c.toJson()).toList(),
        'paperId': paperId,
        'approved': approved,
        'moderationScore': moderationScore,
        'partialNote': partialNote,
        'error': error,
        'liveExcerpt': liveExcerpt,
        'webSearches': webSearches,
      };

  String encode() => jsonEncode(toJson());

  factory GenerationLog.fromJson(Map<String, dynamic> map) => GenerationLog(
        id: (map['id'] ?? AppUtils.newId('log')).toString(),
        kind: (map['kind'] ?? 'generate').toString(),
        subjectId: (map['subjectId'] ?? '').toString(),
        subjectName: (map['subjectName'] ?? '').toString(),
        paperNumber: (map['paperNumber'] as num?)?.toInt() ?? 1,
        paperTitle: (map['paperTitle'] ?? '').toString(),
        model: (map['model'] ?? '').toString(),
        reviewerModel: (map['reviewerModel'] ?? '').toString(),
        budgetMinutes: (map['budgetMinutes'] as num?)?.toInt() ?? 23,
        requestTimeoutSeconds: (map['requestTimeoutSeconds'] as num?)?.toInt() ?? 150,
        startedAtMs: (map['startedAtMs'] as num?)?.toInt() ?? 0,
        finishedAtMs: (map['finishedAtMs'] as num?)?.toInt() ?? 0,
        status: generationStatusFrom(map['status']?.toString()),
        summary: (map['summary'] ?? '').toString(),
        reasoningSummary: (map['reasoningSummary'] ?? '').toString(),
        reasoningFromProvider: map['reasoningFromProvider'] == true,
        promptTokens: (map['promptTokens'] as num?)?.toInt() ?? 0,
        completionTokens: (map['completionTokens'] as num?)?.toInt() ?? 0,
        requests: (map['requests'] as num?)?.toInt() ?? 0,
        retries: (map['retries'] as num?)?.toInt() ?? 0,
        attempts: (map['attempts'] as num?)?.toInt() ?? 1,
        repairs: ((map['repairs'] ?? const []) as List).map((e) => e.toString()).toList(),
        stages: ((map['stages'] ?? const []) as List)
            .whereType<Map>()
            .map((e) => StageSpan.fromJson(e.cast<String, dynamic>()))
            .toList(),
        checks: ((map['checks'] ?? const []) as List)
            .whereType<Map>()
            .map((e) => GenCheck.fromJson(e.cast<String, dynamic>()))
            .toList(),
        paperId: map['paperId']?.toString(),
        approved: map['approved'] is bool ? map['approved'] as bool : null,
        moderationScore: (map['moderationScore'] as num?)?.toInt(),
        partialNote: (map['partialNote'] ?? '').toString(),
        error: (map['error'] ?? '').toString(),
        liveExcerpt: (map['liveExcerpt'] ?? '').toString(),
        webSearches: ((map['webSearches'] ?? const []) as List).map((e) => e.toString()).toList(),
      );

  factory GenerationLog.decode(String source) => GenerationLog.fromJson(
        jsonDecode(source) as Map<String, dynamic>,
      );

  /// Local, offline checks for a paper. Used by the review screen and by the
  /// setter before it calls the AI.
  static List<GenCheck> paperChecks(Paper paper, PaperSpec spec) {
    final checks = <GenCheck>[];
    final result = PaperValidator.validate(paper, spec);

    checks.add(GenCheck(
      name: 'Mark total',
      kind: 'markTotal',
      passed: paper.computedMarks == spec.totalMarks,
      detail: '${paper.computedMarks} of ${spec.totalMarks} marks',
    ));

    final emptySections = paper.sections.where((s) => s.questions.isEmpty).toList();
    checks.add(GenCheck(
      name: 'Every section has questions',
      kind: 'structure',
      passed: paper.sections.isNotEmpty && emptySections.isEmpty,
      detail: paper.sections.isEmpty
          ? 'No sections found'
          : emptySections.isEmpty
              ? '${paper.sections.length} sections'
              : '${emptySections.length} empty section(s)',
    ));

    final missingMemo = paper.allQuestions.where((q) => q.memo.answer.trim().isEmpty).length;
    checks.add(GenCheck(
      name: 'Memo covers every question',
      kind: 'memo',
      passed: paper.allQuestions.isNotEmpty && missingMemo == 0,
      detail: '$missingMemo without a memo answer',
    ));

    final badMcq = paper.allQuestions
        .where((q) => q.type == QuestionType.mcq && (q.options.length < 2 || q.correctIndex == null))
        .length;
    checks.add(GenCheck(
      name: 'Multiple-choice answers are valid',
      kind: 'structure',
      passed: badMcq == 0,
      detail: '$badMcq invalid item(s)',
    ));

    final levelCount = paper.cognitiveSpread.length;
    checks.add(GenCheck(
      name: 'Cognitive spread',
      kind: 'caps',
      passed: levelCount >= 2,
      detail: levelCount >= 2 ? '$levelCount levels used' : 'Only $levelCount level used',
    ));

    checks.add(GenCheck(
      name: 'CAPS paper structure',
      kind: 'caps',
      passed: result.errors.isEmpty,
      detail: result.errors.isEmpty
          ? 'Matches ${spec.label}: ${spec.totalMarks} marks, ${spec.durationMinutes} min'
          : result.errors.first,
    ));

    final formatProblems = result.errors
        .where((e) =>
            e.contains('not allowed for this paper') ||
            e.contains('table, which is not allowed') ||
            e.contains('matching columns, which is not allowed'))
        .length;
    checks.add(GenCheck(
      name: 'Question types follow format rules',
      kind: 'caps',
      passed: formatProblems == 0,
      detail: formatProblems == 0
          ? 'Allowed types and formats only'
          : '$formatProblems format problem(s)',
    ));

    return checks;
  }
}

/// Records a live AI run: stages, streamed text, tokens, retries and checks.
/// Notifies listeners so the screen can update as text arrives.
class ThinkingTracker extends ChangeNotifier {
  ThinkingTracker({
    required this.kind,
    required this.subjectId,
    required this.subjectName,
    required this.paperNumber,
    required this.paperTitle,
    required this.model,
    this.reviewerModel = '',
    required int budgetMinutes,
    this.requestTimeoutSeconds = 150,
    DateTime Function()? clock,
    this.stageTextLimit = 8000,
  }) : _clock = clock ?? DateTime.now {
    _budget = AiBudget(startedAt: _clock(), minutes: budgetMinutes);
    _stages.add(StageSpan(
      stage: GenStage.queued,
      label: GenStage.queued.label,
      startedAtMs: _clock().millisecondsSinceEpoch,
    ));
  }

  final String id = AppUtils.newId('run');
  final String kind;
  final String subjectId;
  final String subjectName;
  final int paperNumber;
  final String paperTitle;
  final String model;
  final String reviewerModel;
  final int requestTimeoutSeconds;

  final DateTime Function() _clock;

  /// Longest streamed text kept for the live view and the log.
  final int stageTextLimit;

  late AiBudget _budget;
  final List<StageSpan> _stages = [];
  final List<GenCheck> _checks = [];
  final List<String> _repairs = [];
  final StringBuffer _reasoning = StringBuffer();
  final StringBuffer _excerpt = StringBuffer();
  final List<String> _webSearches = [];

  int promptTokens = 0;
  int completionTokens = 0;
  int requests = 0;
  int retries = 0;
  int attempts = 1;
  bool reasoningFromProvider = false;
  GenerationStatus status = GenerationStatus.running;
  String summary = '';
  String partialNote = '';
  String error = '';
  String? paperId;
  bool? approved;
  int? moderationScore;

  int _lastNotifyMs = 0;

  AiBudget get budget => _budget;
  List<StageSpan> get stages => List.unmodifiable(_stages);
  List<GenCheck> get checks => List.unmodifiable(_checks);
  List<String> get repairs => List.unmodifiable(_repairs);
  String get reasoningSummary => _reasoning.toString();
  String get excerpt => _excerpt.toString();
  List<String> get webSearches => List.unmodifiable(_webSearches);
  GenStage get currentStage => _stages.isEmpty ? GenStage.queued : _stages.last.stage;
  int get elapsedSeconds =>
      _clock().difference(_budget.startedAt).inSeconds.clamp(0, 1 << 30);
  int get remainingSeconds => _budget.remainingSecondsAt(_clock());
  bool get expired => _budget.expiredAt(_clock());
  int get totalTokens => promptTokens + completionTokens;
  bool get finished => status != GenerationStatus.running;

  /// Clears everything recorded so far so a reused tracker starts a fresh run.
  /// The time budget is restarted from now.
  void reset() {
    _excerpt.clear();
    _reasoning.clear();
    _checks.clear();
    _repairs.clear();
    _webSearches.clear();
    promptTokens = 0;
    completionTokens = 0;
    requests = 0;
    retries = 0;
    attempts = 1;
    reasoningFromProvider = false;
    status = GenerationStatus.running;
    summary = '';
    partialNote = '';
    error = '';
    paperId = null;
    approved = null;
    moderationScore = null;
    _budget = AiBudget(startedAt: _clock(), minutes: _budget.minutes);
    _stages.clear();
    _stages.add(StageSpan(
      stage: GenStage.queued,
      label: GenStage.queued.label,
      startedAtMs: _clock().millisecondsSinceEpoch,
    ));
    _notify(force: true);
  }

  /// Moves to a new stage  /// Moves to a new stage and closes the previous one.
  void setStage(GenStage stage, {String? note, String? label}) {
    final now = _clock().millisecondsSinceEpoch;
    if (_stages.isNotEmpty &&
        _stages.last.stage == stage &&
        _stages.last.endedAtMs == null) {
      if (note != null) _stages[_stages.length - 1] = _stages.last.copyWith(note: note);
      _notify(force: true);
      return;
    }
    if (_stages.isNotEmpty && _stages.last.endedAtMs == null) {
      _stages[_stages.length - 1] = _stages.last.copyWith(endedAtMs: now);
    }
    _stages.add(StageSpan(
      stage: stage,
      label: label ?? stage.label,
      startedAtMs: now,
      note: note,
    ));
    _notify(force: true);
  }

  void noteStage(String note) {
    if (_stages.isEmpty) return;
    _stages[_stages.length - 1] = _stages.last.copyWith(note: note);
    _notify(force: true);
  }

  /// Starts a new attempt at the same stage (for example a retry).
  void countAttempt() {
    attempts++;
    _notify(force: true);
  }

  void countRequest() {
    requests++;
  }

  void noteRetry(String reason) {
    retries++;
    _repairs.add('Retry: $reason');
    _notify(force: true);
  }

  void noteRepair(String what) {
    _repairs.add(what);
    _notify(force: true);
  }

  void noteWebSearch(String query) {
    if (query.trim().isEmpty) return;
    _webSearches.add(query.trim());
    _repairs.add('Web search: ${query.trim()}');
    _notify(force: true);
  }

  void addUsage({int prompt = 0, int completion = 0}) {
    promptTokens += prompt;
    completionTokens += completion;
  }

  /// Appends streamed model text (the paper JSON or marking JSON).
  void pushText(String delta) {
    if (delta.isEmpty) return;
    _excerpt.write(delta);
    if (_excerpt.length > stageTextLimit) {
      final all = _excerpt.toString();
      _excerpt
        ..clear()
        ..write(all.substring(all.length - stageTextLimit));
    }
    _notify();
  }

  /// Appends reasoning that the provider sent (reasoning or reasoning_content).
  void pushReasoning(String delta) {
    if (delta.trim().isEmpty) return;
    reasoningFromProvider = true;
    _reasoning.write(delta);
    if (_reasoning.length > 20000) {
      final all = _reasoning.toString();
      _reasoning
        ..clear()
        ..write(all.substring(all.length - 20000));
    }
    _notify();
  }

  void addCheck(GenCheck check) {
    final index = _checks.lastIndexWhere((c) => c.name == check.name);
    if (index >= 0) {
      _checks[index] = check;
    } else {
      _checks.add(check);
    }
    _notify(force: true);
  }

  void addChecks(Iterable<GenCheck> checks) {
    for (final check in checks) {
      addCheck(check);
    }
  }

  void finish({
    required GenerationStatus status,
    String summary = '',
    String partialNote = '',
    String error = '',
    String? paperId,
    bool? approved,
    int? moderationScore,
  }) {
    final now = _clock().millisecondsSinceEpoch;
    if (_stages.isNotEmpty && _stages.last.endedAtMs == null) {
      _stages[_stages.length - 1] = _stages.last.copyWith(endedAtMs: now);
    }
    _stages.add(StageSpan(
      stage: status == GenerationStatus.complete ? GenStage.done : GenStage.stopped,
      label: status == GenerationStatus.complete ? GenStage.done.label : GenStage.stopped.label,
      startedAtMs: now,
      endedAtMs: now,
    ));
    this.status = status;
    this.summary = summary;
    this.partialNote = partialNote;
    this.error = error;
    this.paperId = paperId ?? this.paperId;
    this.approved = approved ?? this.approved;
    this.moderationScore = moderationScore ?? this.moderationScore;
    _notify(force: true);
  }

  GenerationLog toLog() {
    final now = _clock().millisecondsSinceEpoch;
    return GenerationLog(
      id: id,
      kind: kind,
      subjectId: subjectId,
      subjectName: subjectName,
      paperNumber: paperNumber,
      paperTitle: paperTitle,
      model: model,
      reviewerModel: reviewerModel,
      budgetMinutes: _budget.minutes,
      requestTimeoutSeconds: requestTimeoutSeconds,
      startedAtMs: _budget.startedAt.millisecondsSinceEpoch,
      finishedAtMs: finished ? now : 0,
      status: status,
      summary: summary,
      reasoningSummary: reasoningSummary,
      reasoningFromProvider: reasoningFromProvider,
      promptTokens: promptTokens,
      completionTokens: completionTokens,
      requests: requests,
      retries: retries,
      attempts: attempts,
      repairs: List<String>.from(_repairs),
      stages: List<StageSpan>.from(_stages),
      checks: List<GenCheck>.from(_checks),
      paperId: paperId,
      approved: approved,
      moderationScore: moderationScore,
      partialNote: partialNote,
      error: error,
      liveExcerpt: excerpt,
      webSearches: List<String>.from(_webSearches),
    );
  }

  void _notify({bool force = false}) {
    final now = _clock().millisecondsSinceEpoch;
    if (!force && now - _lastNotifyMs < 120) return;
    _lastNotifyMs = now;
    notifyListeners();
  }
}

/// Pulls complete sections out of a half-finished JSON paper.
///
/// Models stream the JSON from the top, so an interrupted answer often holds
/// some complete section objects. This keeps them instead of throwing the
/// whole run away.
class PartialPaperSalvage {
  PartialPaperSalvage._();

  static List<Map<String, dynamic>> sections(String text) {
    final found = <Map<String, dynamic>>[];
    final key = text.indexOf('"sections"');
    if (key < 0) return found;
    final open = text.indexOf('[', key);
    if (open < 0) return found;

    var depth = 0;
    var inString = false;
    var escaped = false;
    int? sectionStart;

    for (var i = open + 1; i < text.length; i++) {
      final ch = text[i];
      if (inString) {
        if (escaped) {
          escaped = false;
        } else if (ch == r'\') {
          escaped = true;
        } else if (ch == '"') {
          inString = false;
        }
        continue;
      }
      if (ch == '"') {
        inString = true;
        continue;
      }
      if (ch == '{') {
        if (depth == 0) sectionStart = i;
        depth++;
      } else if (ch == '}') {
        depth--;
        if (depth == 0 && sectionStart != null) {
          final chunk = text.substring(sectionStart, i + 1);
          try {
            final decoded = jsonDecode(chunk);
            if (decoded is Map) {
              final section = decoded.cast<String, dynamic>();
              final questions = section['questions'];
              if (questions is List && questions.isNotEmpty) found.add(section);
            }
          } catch (_) {
            // Skip a broken section and keep going.
          }
          sectionStart = null;
        }
      } else if (ch == ']' && depth == 0) {
        break;
      }
    }
    return found;
  }

  /// Builds a paper from whatever complete sections exist. Returns null when
  /// nothing usable arrived.
  static Paper? build({
    required String text,
    required PaperSpec spec,
    required SubjectSpec subject,
    required String difficulty,
    required int? year,
    required String session,
  }) {
    final raw = sections(text);
    if (raw.isEmpty) return null;
    final map = <String, dynamic>{
      'title': '${subject.name} ${spec.label}',
      'sections': raw,
    };
    final paper = PaperValidator.toPaper(map, spec, subject.id,
        difficulty: difficulty, year: year, session: session);
    if (paper.sections.isEmpty || paper.allQuestions.isEmpty) return null;
    return paper;
  }

  /// Describes what arrived and what did not, in plain words.
  static ({List<String> finished, List<String> missing}) describe(
    Paper? paper,
    PaperSpec spec,
  ) {
    final finished = <String>[];
    final missing = <String>[];
    for (var i = 0; i < spec.sections.length; i++) {
      final expected = spec.sections[i];
      final section = (paper != null && i < paper.sections.length) ? paper.sections[i] : null;
      if (section != null && section.questions.isNotEmpty) {
        finished.add('${section.title} (${section.marks} marks)');
      } else {
        missing.add('${expected.title} (${expected.marks} marks)');
      }
    }
    return (finished: finished, missing: missing);
  }
}
