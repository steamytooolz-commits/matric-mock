import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../ai/marker.dart';
import '../data/models.dart';
import '../data/settings.dart';
import '../services/exam_timer.dart';
import '../services/integrity_engine.dart';
import '../services/native_security.dart';
import '../services/presence_monitor.dart';
import '../services/revision_bank.dart';
import '../services/topic_scoring.dart';
import 'providers.dart';

enum ExamPhase { loading, active, submitted }

class ExamState {
  const ExamState({
    required this.paper,
    required this.attempt,
    required this.remainingSeconds,
    this.phase = ExamPhase.active,
    this.paused = false,
    this.events = const [],
    this.risk = 0,
    this.warningStage = 0,
    this.warningSerial = 0,
    this.liveMessage,
    this.liveNote,
    this.aiBusy = false,
    this.autoSubmitted = false,
    this.revision = 0,
    this.submitting = false,
    this.integrity,
  });

  final Paper paper;
  final ExamAttempt attempt;
  final int remainingSeconds;
  final ExamPhase phase;
  final bool paused;
  final List<ProctorEvent> events;
  final double risk;
  final int warningStage;
  final int warningSerial;
  final String? liveMessage;
  final String? liveNote;
  final bool aiBusy;
  final bool autoSubmitted;
  final int revision;
  final bool submitting;
  final IntegrityReport? integrity;

  double get progress {
    final total = attempt.totalSecondsAllowed;
    if (total <= 0) return 0;
    return (1 - remainingSeconds / total).clamp(0.0, 1.0);
  }

  int get secondsUsed => (attempt.totalSecondsAllowed - remainingSeconds).clamp(0, 1 << 30);

  ExamState copyWith({
    Paper? paper,
    ExamAttempt? attempt,
    int? remainingSeconds,
    ExamPhase? phase,
    bool? paused,
    List<ProctorEvent>? events,
    double? risk,
    int? warningStage,
    int? warningSerial,
    String? liveMessage,
    String? liveNote,
    bool? aiBusy,
    bool? autoSubmitted,
    int? revision,
    bool? submitting,
    IntegrityReport? integrity,
    bool clearLive = false,
  }) {
    return ExamState(
      paper: paper ?? this.paper,
      attempt: attempt ?? this.attempt,
      remainingSeconds: remainingSeconds ?? this.remainingSeconds,
      phase: phase ?? this.phase,
      paused: paused ?? this.paused,
      events: events ?? this.events,
      risk: risk ?? this.risk,
      warningStage: warningStage ?? this.warningStage,
      warningSerial: warningSerial ?? this.warningSerial,
      liveMessage: clearLive ? null : (liveMessage ?? this.liveMessage),
      liveNote: clearLive ? null : (liveNote ?? this.liveNote),
      aiBusy: aiBusy ?? this.aiBusy,
      autoSubmitted: autoSubmitted ?? this.autoSubmitted,
      revision: revision ?? this.revision,
      submitting: submitting ?? this.submitting,
      integrity: integrity ?? this.integrity,
    );
  }
}

class ExamController extends Notifier<ExamState?> {
  Timer? _ticker;
  Timer? _saveDebounce;
  ExamTimer? _clock;
  int _lastSaveTick = 0;
  int _lastLiveCallMs = 0;
  int _warningsIssued = 0;
  bool _submitting = false;
  bool _secureConfigured = false;
  AppSettings _settings = AppSettings();
  PresenceMonitor? _presence;
  StreamSubscription<Map<String, String>>? _nativeSub;
  final Map<String, int> _lastEventMs = {};

  @override
  ExamState? build() {
    ref.onDispose(_teardown);
    return null;
  }

  bool get _isExam => state?.attempt.mode == ExamMode.exam;

  Future<void> start({required Paper paper, required ExamMode mode}) async {
    _settings = ref.read(settingsProvider);
    final now = DateTime.now().millisecondsSinceEpoch;
    final attempt = ExamAttempt(
      id: 'attempt-$now-${paper.id}',
      paperId: paper.id,
      subjectId: paper.subjectId,
      paperTitle: paper.title,
      paperNumber: paper.paperNumber,
      mode: mode,
      startedAtMs: now,
      durationMinutes: paper.durationMinutes,
      totalMarks: paper.computedMarks,
      extraTimeMinutes: mode == ExamMode.exam ? _settings.extraTimeMinutes : 0,
      lastSavedAtMs: now,
    );
    await _begin(paper, attempt);
  }

  Future<void> resume({required Paper paper, required ExamAttempt attempt}) async {
    _settings = ref.read(settingsProvider);
    final events = await ref.read(databaseProvider).events(attempt.id);
    _warningsIssued = 0;
    await _begin(paper, attempt, existingEvents: events);
  }

  Future<void> _begin(Paper paper, ExamAttempt attempt,
      {List<ProctorEvent> existingEvents = const []}) async {
    _clock = attempt.mode == ExamMode.exam
        ? ExamTimer(
            startedAt: DateTime.fromMillisecondsSinceEpoch(attempt.startedAtMs),
            allowedSeconds: attempt.totalSecondsAllowed,
          )
        : null;

    final risk = IntegrityEngine.clampRisk(
      existingEvents.fold<double>(0, (sum, e) => sum + e.riskDelta),
    );

    state = ExamState(
      paper: paper,
      attempt: attempt,
      remainingSeconds: _remaining(),
      events: existingEvents,
      risk: risk,
    );
    await ref.read(databaseProvider).saveAttempt(attempt);

    if (attempt.mode == ExamMode.exam) {
      await NativeSecurity.acquireWakeLock();
      await NativeSecurity.startExamService(paper.title);
      await _startProctoring(attempt);
    }
    if (_remaining() <= 0 && attempt.mode == ExamMode.exam) {
      await submit(auto: true);
      return;
    }
    _startTicker();
    _persistSoon();
  }

  int _remaining() {
    final s = state;
    if (s == null) return 0;
    if (s.attempt.mode != ExamMode.exam) return s.attempt.totalSecondsAllowed;
    final clock = _clock;
    if (clock == null) return s.remainingSeconds;
    return clock.remainingAt(DateTime.now());
  }

  void _startTicker() {
    _ticker?.cancel();
    if (!_isExam) return;
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      final s = state;
      if (s == null || s.phase != ExamPhase.active || s.paused) return;
      final remaining = _remaining();
      if (remaining <= 0) {
        _ticker?.cancel();
        state = s.copyWith(remainingSeconds: 0);
        submit(auto: true);
        return;
      }
      final used = s.attempt.totalSecondsAllowed - remaining;
      s.attempt.timeUsedSeconds = used;
      state = s.copyWith(remainingSeconds: remaining, revision: s.revision + 1);
      final now = DateTime.now().millisecondsSinceEpoch;
      if (now - _lastSaveTick > 5000) {
        _lastSaveTick = now;
        _saveNow();
      }
    });
  }

  void pauseOrResume() {
    final s = state;
    if (s == null) return;
    if (s.attempt.mode == ExamMode.exam) return;
    state = s.copyWith(paused: !s.paused, revision: s.revision + 1);
  }

  void setText(String questionId, String text) {
    final s = state;
    if (s == null || s.phase != ExamPhase.active) return;
    final existing = s.attempt.answers[questionId] ?? const AnswerRecord();
    s.attempt.answers[questionId] =
        existing.copyWith(text: text, clearMarks: true);
    _touch();
  }

  void selectOption(String questionId, int index) {
    final s = state;
    if (s == null || s.phase != ExamPhase.active) return;
    final existing = s.attempt.answers[questionId] ?? const AnswerRecord();
    s.attempt.answers[questionId] = existing.copyWith(selectedIndex: index, clearMarks: true);
    _touch();
  }

  void toggleFlag(String questionId) {
    final s = state;
    if (s == null) return;
    if (s.attempt.flagged.contains(questionId)) {
      s.attempt.flagged.remove(questionId);
    } else {
      s.attempt.flagged.add(questionId);
    }
    _touch();
  }

  void _touch() {
    final s = state;
    if (s == null) return;
    s.attempt.lastSavedAtMs = DateTime.now().millisecondsSinceEpoch;
    state = s.copyWith(revision: s.revision + 1);
    _persistSoon();
  }

  void _persistSoon() {
    _saveDebounce?.cancel();
    _saveDebounce = Timer(const Duration(milliseconds: 350), _saveNow);
  }

  Future<void> _saveNow() async {
    final s = state;
    if (s == null) return;
    try {
      await ref.read(databaseProvider).saveAttempt(s.attempt);
    } catch (_) {
      // Storage errors must not interrupt an exam.
    }
  }

  // ------------------------------------------------------------ proctoring
  Future<void> _startProctoring(ExamAttempt attempt) async {
    final proctoring = _settings.proctoring;
    if (!_secureConfigured) {
      _secureConfigured = true;
      await NativeSecurity.setSecure(true);
      await NativeSecurity.startScreenshotDetection();
      _nativeSub = NativeSecurity.events.listen((event) {
        reportEvent(event['type'] ?? 'unknown', event['detail'] ?? '');
      });
    }

    if (proctoring.enabled('debugger') && await NativeSecurity.isDebuggerAttached()) {
      await _recordEvent('debugger', 'USB debugging or a debugger is attached.');
    }
    if (proctoring.enabled('root') && await NativeSecurity.isRooted()) {
      await _recordEvent('root', 'The device appears to be rooted.');
    }
    if (proctoring.enabled('overlay') && await NativeSecurity.isOverlayActive()) {
      await _recordEvent('overlay', 'Another app can draw over this app.');
    }
    if (proctoring.enabled('splitScreen') && await NativeSecurity.isMultiWindow()) {
      await _recordEvent('splitScreen', 'The app was opened in multi-window mode.');
    }
    if (proctoring.enabled('pip') && await NativeSecurity.isPictureInPicture()) {
      await _recordEvent('pip', 'Picture-in-picture mode is active.');
    }
    if (await NativeSecurity.isEmulator()) {
      await _recordEvent('emulator', 'The app is running on an emulator.');
    }

    if (proctoring.presenceConsent && proctoring.enabled('presence')) {
      final monitor = PresenceMonitor(onEvent: (type, detail) {
        reportEvent(type, detail, allowZeroWeight: true);
      });
      final error = await monitor.start();
      if (error == null) {
        _presence = monitor;
      }
    }
  }

  void onLifecycleChanged(AppLifecycleState lifecycle) {
    final s = state;
    if (s == null || s.attempt.mode != ExamMode.exam || s.phase != ExamPhase.active) return;
    switch (lifecycle) {
      case AppLifecycleState.paused:
      case AppLifecycleState.hidden:
      case AppLifecycleState.detached:
        reportEvent('lifecycle', 'The app left the foreground.');
        break;
      case AppLifecycleState.inactive:
        reportEvent('screenOff', 'The screen was turned off or covered.');
        break;
      case AppLifecycleState.resumed:
        _syncClock();
        _checkWindowState();
        break;
    }
  }

  /// Recalculates the countdown from the real wall clock. The exam timer never
  /// counts ticks, so it stays correct after the app was in the background or
  /// the screen was off.
  void _syncClock() {
    final s = state;
    if (s == null || s.attempt.mode != ExamMode.exam || s.phase != ExamPhase.active) return;
    final remaining = _remaining();
    if (remaining <= 0) {
      _ticker?.cancel();
      state = s.copyWith(remainingSeconds: 0);
      unawaited(submit(auto: true));
      return;
    }
    s.attempt.timeUsedSeconds = s.attempt.totalSecondsAllowed - remaining;
    state = s.copyWith(remainingSeconds: remaining, revision: s.revision + 1);
  }

  Future<void> _checkWindowState() async {
    if (state == null) return;
    if (await NativeSecurity.isMultiWindow()) {
      reportEvent('splitScreen', 'Multi-window mode detected on return.');
    }
    if (await NativeSecurity.isPictureInPicture()) {
      reportEvent('pip', 'Picture-in-picture detected on return.');
    }
    if (await NativeSecurity.isOverlayActive()) {
      reportEvent('overlay', 'Overlay permission is still active.');
    }
  }

  void onDisplayChanged() => reportEvent('displayChange', 'Display size or density changed.');

  void onRotated() => reportEvent('rotation', 'The device was rotated.');

  void onMultiTouch(int pointers) {
    if (pointers < 3) return;
    reportEvent('multiTouch', '$pointers fingers were on the screen at once.');
  }

  void onLongGesture() => reportEvent('longGesture', 'A long press or swipe gesture was detected.');

  void onPasteAttempt([String? text]) {
    final length = text?.length ?? 0;
    reportEvent('paste', 'Text was pasted into an answer field${length > 0 ? ' ($length characters)' : ''}.');
  }

  void reportEvent(String type, String detail, {bool allowZeroWeight = false}) {
    final s = state;
    if (s == null || s.attempt.mode != ExamMode.exam || s.phase != ExamPhase.active) return;
    if (!allowZeroWeight && !_detectorEnabled(type)) return;
    final now = DateTime.now().millisecondsSinceEpoch;
    final last = _lastEventMs[type] ?? 0;
    if (now - last < 4000) return;
    _lastEventMs[type] = now;
    _recordEvent(type, detail);
  }

  bool _detectorEnabled(String type) {
    final proctoring = _settings.proctoring;
    const map = {
      'lifecycle': 'lifecycle',
      'screenOff': 'screenOff',
      'splitScreen': 'splitScreen',
      'pip': 'pip',
      'overlay': 'overlay',
      'displayChange': 'displayChange',
      'rotation': 'rotation',
      'keyboard': 'keyboard',
      'paste': 'paste',
      'multiTouch': 'multiTouch',
      'longGesture': 'multiTouch',
      'volume': 'volume',
      'screenshot': 'screenshot',
      'debugger': 'debugger',
      'root': 'root',
      'noFace': 'presence',
      'multipleFaces': 'presence',
    };
    final key = map[type];
    if (key == null) return true;
    return proctoring.enabled(key);
  }

  Future<void> _recordEvent(String type, String detail) async {
    final s = state;
    if (s == null) return;
    final delta = IntegrityEngine.deltaFor(type, _settings.proctoring.strictness);
    final event = ProctorEvent(
      attemptId: s.attempt.id,
      timestampMs: DateTime.now().millisecondsSinceEpoch,
      type: type,
      severity: IntegrityEngine.severityFor(type),
      detail: detail,
      riskDelta: delta,
    );
    try {
      await ref.read(databaseProvider).insertEvent(event);
    } catch (_) {}

    final updated = [...s.events, event];
    final risk = IntegrityEngine.clampRisk(s.risk + delta);
    final stage = IntegrityEngine.warningStage(risk, _settings.proctoring);
    var serial = s.warningSerial;
    String? message = s.liveMessage;
    var submitted = false;

    if (stage > s.warningStage && stage > 0) {
      _warningsIssued++;
      serial++;
      message = IntegrityEngine.warningMessage(stage);
      if (stage == 3 && _settings.proctoring.autoSubmitEnabled) {
        submitted = true;
      }
    }

    state = s.copyWith(
      events: updated,
      risk: risk,
      warningStage: stage,
      warningSerial: serial,
      liveMessage: message,
      revision: s.revision + 1,
    );
    _persistSoon();

    if (submitted) {
      await submit(auto: true);
      return;
    }

    if (_settings.aiReady &&
        IntegrityEngine.baseWeight(type) >= 4 &&
        DateTime.now().millisecondsSinceEpoch - _lastLiveCallMs > 45000) {
      _lastLiveCallMs = DateTime.now().millisecondsSinceEpoch;
      unawaited(_runLiveAi(type));
    }
  }

  Future<void> _runLiveAi(String trigger) async {
    final s = state;
    if (s == null) return;
    state = s.copyWith(aiBusy: true);
    final assessment = await ref.read(liveModeratorProvider).assess(
          subjectName: s.paper.title,
          risk: s.risk,
          recentEvents: s.events,
          trigger: trigger,
        );
    final current = state;
    if (current == null) return;
    if (assessment == null) {
      state = current.copyWith(aiBusy: false);
      return;
    }
    final note = ProctorEvent(
      attemptId: current.attempt.id,
      timestampMs: DateTime.now().millisecondsSinceEpoch,
      type: 'aiModerator',
      severity: 'info',
      detail: assessment.riskNote.isEmpty ? assessment.message : assessment.riskNote,
      riskDelta: 0,
    );
    try {
      await ref.read(databaseProvider).insertEvent(note);
    } catch (_) {}
    state = current.copyWith(
      aiBusy: false,
      events: [...current.events, note],
      liveMessage: assessment.action == 'calm' ? current.liveMessage : assessment.message,
      liveNote: assessment.riskNote,
      revision: current.revision + 1,
    );
  }

  void clearLiveMessage() {
    final s = state;
    if (s == null) return;
    state = s.copyWith(clearLive: true, revision: s.revision + 1);
  }

  // ---------------------------------------------------------------- submit
  Future<void> submit({bool auto = false}) async {
    final s = state;
    if (s == null || s.phase == ExamPhase.submitted || _submitting) return;
    _submitting = true;
    _ticker?.cancel();
    _saveDebounce?.cancel();
    state = s.copyWith(submitting: true);

    var total = 0.0;
    for (final q in s.paper.allQuestions) {
      final answer = s.attempt.answers[q.id];
      if (answer == null) continue;
      final outcome = MarkerService.estimate(q, answer);
      s.attempt.answers[q.id] = answer.copyWith(
        awardedMarks: outcome.marks,
        feedback: outcome.feedback,
        aiMarked: false,
        manuallyMarked: false,
      );
      total += outcome.marks;
    }

    s.attempt.score = total;
    s.attempt.submitted = true;
    s.attempt.submittedAtMs = DateTime.now().millisecondsSinceEpoch;
    s.attempt.timeUsedSeconds = s.attempt.mode == ExamMode.exam
        ? (s.attempt.totalSecondsAllowed - _remaining()).clamp(0, 1 << 30)
        : ((s.attempt.submittedAtMs! - s.attempt.startedAtMs) ~/ 1000);

    final integrity = IntegrityEngine.buildReport(
      attemptId: s.attempt.id,
      events: s.events,
      settings: _settings.proctoring,
      autoSubmitted: auto,
      warningsIssued: _warningsIssued,
    );
    s.attempt.integrity = integrity;

    try {
      final db = ref.read(databaseProvider);
      await db.saveAttempt(s.attempt);
      final topicResults = TopicScoring.resultsForQuestions(
        attemptId: s.attempt.id,
        subjectId: s.attempt.subjectId,
        questions: s.paper.allQuestions,
        answers: s.attempt.answers,
        createdAtMs: s.attempt.submittedAtMs,
      );
      await db.saveTopicResults(s.attempt.id, topicResults);
      await RevisionBank.syncAfterMarking(
        db: db,
        attemptId: s.attempt.id,
        subjectId: s.attempt.subjectId,
        questions: s.paper.allQuestions,
        answers: s.attempt.answers,
      );
      await db.logActivity(
        kind: s.attempt.mode == ExamMode.exam ? 'exam' : 'practice',
        subjectId: s.attempt.subjectId,
        attemptId: s.attempt.id,
        timestampMs: s.attempt.submittedAtMs,
      );
    } catch (_) {}

    ref.invalidate(dashboardProvider);
    ref.invalidate(allAttemptsProvider);
    ref.invalidate(submittedAttemptsProvider);
    ref.invalidate(progressDashboardProvider);
    ref.invalidate(topicResultsProvider);
    ref.invalidate(weakAreasProvider);
    ref.invalidate(revisionBankProvider);
    ref.invalidate(dueRevisionCardsProvider);

    await _stopProctoring();

    state = s.copyWith(
      phase: ExamPhase.submitted,
      submitting: false,
      autoSubmitted: auto,
      integrity: integrity,
      remainingSeconds: _remaining(),
    );
    _submitting = false;
  }

  Future<void> _stopProctoring() async {
    await _presence?.stop();
    await NativeSecurity.stopExamService();
    await NativeSecurity.releaseWakeLock();
    _presence = null;
    await _nativeSub?.cancel();
    _nativeSub = null;
    if (_secureConfigured) {
      await NativeSecurity.stopScreenshotDetection();
      await NativeSecurity.setSecure(false);
      _secureConfigured = false;
    }
  }

  Future<void> discard() async {
    final s = state;
    _ticker?.cancel();
    _saveDebounce?.cancel();
    await _stopProctoring();
    if (s != null) {
      try {
        await ref.read(databaseProvider).deleteAttempt(s.attempt.id);
      } catch (_) {}
    }
    state = null;
  }

  void reset() {
    _ticker?.cancel();
    _saveDebounce?.cancel();
    state = null;
  }

  void _teardown() {
    _ticker?.cancel();
    _saveDebounce?.cancel();
    _presence?.stop();
    _nativeSub?.cancel();
    NativeSecurity.stopExamService();
    NativeSecurity.releaseWakeLock();
    if (_secureConfigured) {
      NativeSecurity.stopScreenshotDetection();
      NativeSecurity.setSecure(false);
      _secureConfigured = false;
    }
  }
}

final examControllerProvider =
    NotifierProvider<ExamController, ExamState?>(ExamController.new);
