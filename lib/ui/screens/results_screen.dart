import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../ai/thinking.dart';
import '../../core/theme.dart';
import '../../core/utils.dart';
import '../../data/caps_data.dart';
import '../../data/models.dart';
import '../../services/gamification.dart';
import '../../services/revision_bank.dart';
import '../../services/topic_scoring.dart';
import '../../state/exam_controller.dart';
import '../../state/providers.dart';
import '../helpers.dart';
import '../widgets/common.dart';
import '../widgets/thinking_panel.dart';
import 'integrity_report_screen.dart';
import 'thinking_review_screen.dart';

class ResultsScreen extends ConsumerStatefulWidget {
  const ResultsScreen({super.key, required this.attemptId});

  final String attemptId;

  @override
  ConsumerState<ResultsScreen> createState() => _ResultsScreenState();
}

class _ResultsScreenState extends ConsumerState<ResultsScreen> {
  bool _confettiShown = false;
  bool _busy = false;
  String _busyLabel = '';
  ThinkingTracker? _tracker;
  String? _lastLogId;
  bool _proctorAutoTried = false;

  Future<void> _run(String label, Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _busyLabel = label;
    });
    try {
      await action();
    } catch (e) {
      if (mounted) showSnack(context, e.toString(), error: true);
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _busyLabel = '';
        });
      }
    }
  }

  Future<void> _aiMark(Paper paper, ExamAttempt attempt) async {
    if (_busy) return;
    final settings = ref.read(settingsProvider);
    final tracker = ThinkingTracker(
      kind: 'mark',
      subjectId: paper.subjectId,
      subjectName: CapsData.subjectName(paper.subjectId),
      paperNumber: paper.paperNumber,
      paperTitle: paper.title,
      model: settings.markerModel,
      budgetMinutes: settings.aiBudgetMinutes,
    );
    setState(() {
      _busy = true;
      _busyLabel = 'AI marker is working...';
      _tracker = tracker;
    });
    final db = ref.read(databaseProvider);
    try {
      final results =
          await ref.read(markerProvider).aiMark(paper, attempt.answers, tracker: tracker);
      tracker.paperId = paper.id;
      if (results.isEmpty) {
        await db.saveLog(tracker.toLog());
        ref.invalidate(recentLogsProvider);
        if (mounted) showSnack(context, 'No open answers to mark.');
        return;
      }
      var total = 0.0;
      for (final q in paper.allQuestions) {
        final existing = attempt.answers[q.id];
        if (existing == null) continue;
        final result = results[q.id];
        if (result != null) {
          attempt.answers[q.id] = existing.copyWith(
            awardedMarks: result.marks,
            feedback: result.feedback,
            aiMarked: true,
          );
        }
        total += attempt.answers[q.id]?.awardedMarks ?? 0;
      }
      attempt.score = total;
      attempt.aiMarked = true;
      await db.saveAttempt(attempt);
      await _syncCoach(paper, attempt);
      await db.saveLog(tracker.toLog());
      ref.invalidate(attemptProvider(widget.attemptId));
      ref.invalidate(dashboardProvider);
      ref.invalidate(submittedAttemptsProvider);
      ref.invalidate(paperLogsProvider(paper.id));
      ref.invalidate(recentLogsProvider);
      if (mounted) {
        setState(() => _lastLogId = tracker.id);
        showSnack(context, 'AI marking applied. You can still adjust marks.');
      }
    } catch (e) {
      tracker.paperId = paper.id;
      if (!tracker.finished) {
        tracker.finish(status: GenerationStatus.failed, error: '$e');
      }
      await db.saveLog(tracker.toLog());
      ref.invalidate(recentLogsProvider);
      if (mounted) showSnack(context, e.toString(), error: true);
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _busyLabel = '';
          _tracker = null;
        });
      }
    }
  }

  Future<void> _runProctor(Paper paper, ExamAttempt attempt) async {
    if (_busy) return;
    final settings = ref.read(settingsProvider);
    final tracker = ThinkingTracker(
      kind: 'proctor',
      subjectId: paper.subjectId,
      subjectName: CapsData.subjectName(paper.subjectId),
      paperNumber: paper.paperNumber,
      paperTitle: paper.title,
      model: settings.proctorModel,
      budgetMinutes: settings.aiBudgetMinutes,
    );
    setState(() {
      _busy = true;
      _busyLabel = 'AI proctor is checking the session...';
      _tracker = tracker;
    });
    final db = ref.read(databaseProvider);
    try {
      final events = await db.events(attempt.id);
      final allAttempts = await db.attempts(limit: 100);
      final others = allAttempts
          .where((a) => a.id != attempt.id && a.paperId == attempt.paperId)
          .toList();
      final outcome = await ref.read(proctorProvider).evaluate(
            attempt: attempt,
            paper: paper,
            events: events,
            otherAttempts: others,
            tracker: tracker,
          );
      await db.saveAttempt(outcome.attempt);
      tracker.paperId = paper.id;
      tracker.finish(
        status: outcome.failed ? GenerationStatus.failed : GenerationStatus.complete,
        summary: outcome.failed
            ? 'FAILED by the AI proctor: ${outcome.report.reasonLine}'
            : outcome.report.summary,
        error: outcome.failed ? outcome.report.reasonLine : '',
        paperId: paper.id,
      );
      await db.saveLog(tracker.toLog());
      ref.invalidate(attemptProvider(widget.attemptId));
      ref.invalidate(allAttemptsProvider);
      ref.invalidate(submittedAttemptsProvider);
      ref.invalidate(dashboardProvider);
      ref.invalidate(recentLogsProvider);
      ref.invalidate(paperLogsProvider(paper.id));
      if (mounted) {
        setState(() => _lastLogId = tracker.id);
        showSnack(
          context,
          outcome.failed
              ? 'FAILED by the AI proctor: ${outcome.report.reasonLine}'
              : 'AI proctor: passed. ${outcome.report.summary}',
          error: outcome.failed,
        );
      }
    } catch (e) {
      tracker.paperId = paper.id;
      if (!tracker.finished) {
        tracker.finish(status: GenerationStatus.failed, error: '$e');
      }
      await db.saveLog(tracker.toLog());
      ref.invalidate(recentLogsProvider);
      if (mounted) showSnack(context, 'AI proctor could not finish: $e', error: true);
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _busyLabel = '';
          _tracker = null;
        });
      }
    }
  }

  Future<void> _manualMark(Paper paper, ExamAttempt attempt, QuestionItem q) async {
    final existing = attempt.answers[q.id];
    final controller = TextEditingController(
      text: (existing?.awardedMarks ?? 0).toString(),
    );
    final feedback = TextEditingController(text: existing?.feedback ?? '');
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: Text('Mark question ${q.number}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Out of ${q.marks} marks',
                style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
            const SizedBox(height: 10),
            TextField(
              controller: controller,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Marks awarded'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: feedback,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'Feedback (optional)'),
            ),
            const SizedBox(height: 12),
            Text('Memo: ${q.memo.answer}',
                style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary)),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Save mark'),
          ),
        ],
      ),
    );
    if (saved != true) return;
    final marks = double.tryParse(controller.text.trim().replaceAll(',', '.'));
    if (marks == null) {
      if (mounted) showSnack(context, 'Enter a number for the mark.', error: true);
      return;
    }
    final answer = existing ?? const AnswerRecord();
    attempt.answers[q.id] = answer.copyWith(
      awardedMarks: marks.clamp(0, q.marks.toDouble()),
      feedback: feedback.text.trim(),
      manuallyMarked: true,
    );
    var total = 0.0;
    for (final qq in paper.allQuestions) {
      total += attempt.answers[qq.id]?.awardedMarks ?? 0;
    }
    attempt.score = total;
    await ref.read(databaseProvider).saveAttempt(attempt);
    await _syncCoach(paper, attempt);
    ref.invalidate(attemptProvider(widget.attemptId));
    ref.invalidate(dashboardProvider);
    ref.invalidate(submittedAttemptsProvider);
    ref.invalidate(allAttemptsProvider);
  }

  /// Re-scores the topic table and keeps the revision bank in step after any
  /// marking change (AI mark or manual adjustment).
  Future<void> _syncCoach(Paper paper, ExamAttempt attempt) async {
    final db = ref.read(databaseProvider);
    final results = TopicScoring.resultsForQuestions(
      attemptId: attempt.id,
      subjectId: paper.subjectId,
      questions: paper.allQuestions,
      answers: attempt.answers,
      createdAtMs: attempt.submittedAtMs ?? DateTime.now().millisecondsSinceEpoch,
    );
    await db.saveTopicResults(attempt.id, results);
    await RevisionBank.syncAfterMarking(
      db: db,
      attemptId: attempt.id,
      subjectId: paper.subjectId,
      questions: paper.allQuestions,
      answers: attempt.answers,
    );
    ref.invalidate(topicResultsProvider);
    ref.invalidate(weakAreasProvider);
    ref.invalidate(revisionBankProvider);
    ref.invalidate(dueRevisionCardsProvider);
    ref.invalidate(progressDashboardProvider);
  }

  Future<void> _export(String kind, Paper paper, ExamAttempt attempt) async {
    final pdf = ref.read(pdfServiceProvider);
    await _run('Building PDF...', () async {
      final file = switch (kind) {
        'script' => await pdf.markedScript(paper, attempt),
        'integrity' => await pdf.integrityReport(attempt, paper),
        _ => await pdf.resultsReport(paper, attempt),
      };
      if (mounted) {
        showSnack(context, 'Saved to ${file.path}');
        await pdf.share(file, subject: paper.title);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final attemptAsync = ref.watch(attemptProvider(widget.attemptId));
    final attempt = attemptAsync.value;

    if (attempt == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Results')),
        body: attemptAsync.isLoading
            ? const Center(child: CircularProgressIndicator())
            : const EmptyState(
                icon: Icons.description_outlined,
                title: 'Result not found',
                message: 'This attempt is no longer on the device.',
              ),
      );
    }

    final paperAsync = ref.watch(paperProvider(attempt.paperId));
    final paper = paperAsync.value;

    if (paper == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Results')),
        body: paperAsync.isLoading
            ? const Center(child: CircularProgressIndicator())
            : const EmptyState(
                icon: Icons.folder_off_outlined,
                title: 'Paper deleted',
                message: 'The paper for this attempt was deleted, so detailed marking '
                    'is not available. The score is still saved.',
              ),
      );
    }

    final settings = ref.watch(settingsProvider);
    if (!_proctorAutoTried &&
        attempt.submitted &&
        attempt.proctor == null &&
        settings.aiReady &&
        settings.proctoring.aiProctorEnabled) {
      _proctorAutoTried = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _runProctor(paper, attempt);
      });
    }

    if (!_confettiShown) {
      _confettiShown = true;
      if (attempt.percentage >= 50 && !attempt.failedByProctor) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) showConfetti(context);
        });
      }
    }

    final subject = CapsData.subjectOrThrow(paper.subjectId);
    final accent = accentFor(paper.subjectId);
    final level = AppUtils.capsLevel(attempt.percentage);
    final feedback = Gamification.topicFeedback(paper, attempt);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Results'),
        actions: [
          PopupMenuButton<String>(
            onSelected: (value) {
              if (value == 'results') _export('results', paper, attempt);
              if (value == 'script') _export('script', paper, attempt);
              if (value == 'integrity') _export('integrity', paper, attempt);
            },
            itemBuilder: (context) => const [
              PopupMenuItem(value: 'results', child: Text('Results and readiness PDF')),
              PopupMenuItem(value: 'script', child: Text('Answer script PDF')),
              PopupMenuItem(value: 'integrity', child: Text('Integrity report PDF')),
            ],
          ),
        ],
      ),
      body: Stack(
        children: [
          ListView(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
            children: [
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  gradient: LinearGradient(
                    colors: [accent.withValues(alpha: 0.22), AppColors.surface],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  border: Border.all(color: accent.withValues(alpha: 0.35)),
                ),
                child: Row(
                  children: [
                    ProgressRing(
                      value: attempt.percentage / 100,
                      size: 92,
                      strokeWidth: 9,
                      color: accent,
                      center: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text('${attempt.percentage.toStringAsFixed(0)}%',
                              style: const TextStyle(
                                  fontSize: 21, fontWeight: FontWeight.w800)),
                          Text('${(attempt.score ?? 0).toStringAsFixed(0)}/${attempt.totalMarks}',
                              style: const TextStyle(
                                  fontSize: 9.5, color: AppColors.textSecondary)),
                        ],
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              LevelBadge(level: level, size: 34),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Level $level',
                                  style: const TextStyle(
                                      fontSize: 16, fontWeight: FontWeight.w800),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(AppUtils.capsLevelLabel(level),
                              style: const TextStyle(
                                  fontSize: 11.5, color: AppColors.textSecondary)),
                          const SizedBox(height: 10),
                          Text(subject.shortName,
                              style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: accent)),
                          Text(
                            attempt.mode == ExamMode.exam ? 'Timed exam' : 'Practice paper',
                            style: const TextStyle(
                                fontSize: 10.5, color: AppColors.textSecondary),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Time used: ${AppUtils.formatDuration((attempt.timeUsedSeconds / 60).round())}',
                            style: const TextStyle(
                                fontSize: 10.5, color: AppColors.textSecondary),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (attempt.proctor != null) ...[
                const SizedBox(height: 12),
                _proctorCard(attempt.proctor!),
              ],
              if (settings.aiReady &&
                  settings.proctoring.aiProctorEnabled &&
                  !attempt.failedByProctor) ...[
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: _busy ? null : () => _runProctor(paper, attempt),
                  icon: const Icon(Icons.gavel_outlined, size: 17),
                  label: Text(attempt.proctor == null
                      ? 'Check with the AI proctor'
                      : 'Check again with the AI proctor'),
                ),
              ],
              const SizedBox(height: 12),
              Row(
                children: [
                  if (settings.aiReady)
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _busy ? null : () => _aiMark(paper, attempt),
                        icon: const Icon(Icons.smart_toy_outlined, size: 17),
                        label: const Text('Mark with AI'),
                      ),
                    ),
                  if (settings.aiReady) const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _busy ? null : () => _export('script', paper, attempt),
                      icon: const Icon(Icons.picture_as_pdf, size: 17),
                      label: const Text('Script PDF'),
                    ),
                  ),
                ],
              ),
              if (_lastLogId != null) ...[
                const SizedBox(height: 6),
                TextButton.icon(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => ThinkingReviewScreen(logId: _lastLogId!),
                    ),
                  ),
                  icon: const Icon(Icons.history, size: 16),
                  label: const Text('Open the AI marking record'),
                ),
              ],
              if (attempt.aiMarked) ...[
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Icon(Icons.smart_toy_outlined,
                        size: 13, color: AppColors.consumer),
                    const SizedBox(width: 5),
                    const Text('Open answers were marked by AI. Adjust any mark you disagree with.',
                        style: TextStyle(fontSize: 10.5, color: AppColors.textSecondary)),
                  ],
                ),
              ],
              const SizedBox(height: 16),
              SectionHeader('Section breakdown'),
              AppCard(
                child: Column(
                  children: paper.sections.map((section) {
                    var earned = 0.0;
                    for (final q in section.questions) {
                      earned += attempt.answers[q.id]?.awardedMarks ?? 0;
                    }
                    return _bar(section.title, earned, section.marks.toDouble(), accent);
                  }).toList(),
                ),
              ),
              const SizedBox(height: 16),
              SectionHeader('Strengths and focus areas'),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: AppCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(
                            children: [
                              Icon(Icons.trending_up, size: 16, color: AppColors.success),
                              SizedBox(width: 5),
                              Text('Strengths',
                                  style: TextStyle(
                                      fontSize: 12, fontWeight: FontWeight.w700)),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            feedback.strengths.isEmpty
                                ? 'Keep practising to build strengths.'
                                : feedback.strengths.join(', '),
                            style: const TextStyle(
                                fontSize: 11.5,
                                color: AppColors.textSecondary,
                                height: 1.4),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: AppCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(
                            children: [
                              Icon(Icons.trending_down, size: 16, color: AppColors.warning),
                              SizedBox(width: 5),
                              Text('Focus on',
                                  style: TextStyle(
                                      fontSize: 12, fontWeight: FontWeight.w700)),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            feedback.weaknesses.isEmpty
                                ? 'No clear weak spots.'
                                : feedback.weaknesses.join(', '),
                            style: const TextStyle(
                                fontSize: 11.5,
                                color: AppColors.textSecondary,
                                height: 1.4),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              if (attempt.integrity != null) ...[
                const SizedBox(height: 16),
                SectionHeader('Exam integrity'),
                AppCard(
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => IntegrityReportScreen(attemptId: attempt.id),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        attempt.integrity!.rating == 'clean'
                            ? Icons.verified_user_outlined
                            : Icons.gpp_maybe_outlined,
                        color: attempt.integrity!.riskScore < 30
                            ? AppColors.success
                            : AppColors.warning,
                        size: 24,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${attempt.integrity!.events.length} events - '
                              '${attempt.integrity!.riskScore.round()}/100',
                              style: const TextStyle(
                                  fontSize: 12.5, fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 2),
                            Text(attempt.integrity!.summary,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    fontSize: 10.5,
                                    color: AppColors.textSecondary,
                                    height: 1.35)),
                          ],
                        ),
                      ),
                      const Icon(Icons.chevron_right, color: AppColors.textSecondary),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 16),
              SectionHeader('Question by question'),
              ...paper.allQuestions.map((q) => _questionResult(paper, attempt, q)),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () {
                  ref.read(examControllerProvider.notifier).reset();
                  Navigator.of(context).popUntil((route) => route.isFirst);
                },
                icon: const Icon(Icons.done_all, size: 17),
                label: const Text('Done'),
              ),
            ],
          ),
          if (_busy)
            Positioned.fill(
              child: Container(
                color: AppColors.background.withValues(alpha: 0.94),
                child: SafeArea(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: _tracker != null
                        ? ThinkingPanel(
                            tracker: _tracker!,
                            accent: AppColors.consumer,
                            title: _busyLabel.isEmpty ? 'AI marker is working' : _busyLabel,
                          )
                        : Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const CircularProgressIndicator(),
                                const SizedBox(height: 12),
                                Text(_busyLabel,
                                    style: const TextStyle(
                                        color: AppColors.textSecondary)),
                              ],
                            ),
                          ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _proctorCard(ProctorReport report) {
    final failed = report.failed;
    final color = failed ? AppColors.danger : AppColors.success;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.55), width: failed ? 1.5 : 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(failed ? Icons.gpp_bad : Icons.verified_user, color: color, size: 22),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  report.verdictLabel,
                  style: TextStyle(
                      fontSize: 13.5, fontWeight: FontWeight.w800, color: color),
                ),
              ),
              Pill(proctorAiStrictnessLabel(report.strictness), color: color),
            ],
          ),
          const SizedBox(height: 8),
          Text(report.summary, style: const TextStyle(fontSize: 11.5, height: 1.4)),
          if (report.findings.isNotEmpty) ...[
            const SizedBox(height: 10),
            ...report.findings.map((f) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: color.withValues(alpha: 0.3)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(f.category,
                            style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                color: color)),
                        const SizedBox(height: 3),
                        Text(f.reason,
                            style: const TextStyle(
                                fontSize: 11.5, fontWeight: FontWeight.w600, height: 1.35)),
                        if (f.time.trim().isNotEmpty) ...[
                          const SizedBox(height: 3),
                          Text('Time: ${f.time}',
                              style: const TextStyle(
                                  fontSize: 10.5, color: AppColors.textSecondary)),
                        ],
                        if (f.evidence.trim().isNotEmpty) ...[
                          const SizedBox(height: 3),
                          Text('Evidence: ${f.evidence}',
                              style: const TextStyle(
                                  fontSize: 10.5,
                                  color: AppColors.textSecondary,
                                  height: 1.35)),
                        ],
                      ],
                    ),
                  ),
                )),
          ],
          if (failed) ...[
            const SizedBox(height: 2),
            const Text(
              'The final result for this session is FAIL. The score and any later marking '
              'step cannot override the AI proctor.',
              style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.danger,
                  height: 1.35),
            ),
          ],
          const SizedBox(height: 6),
          Text(
            'Checked by ${report.model.isEmpty ? 'the AI proctor' : report.model}',
            style: const TextStyle(fontSize: 10, color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }

  Widget _bar(String label, double earned, double total, Color accent) {
    final ratio = total <= 0 ? 0.0 : (earned / total).clamp(0.0, 1.0);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11.5)),
              ),
              Text('${earned.toStringAsFixed(0)}/${total.toStringAsFixed(0)}',
                  style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textSecondary)),
            ],
          ),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: LinearProgressIndicator(
              value: ratio,
              minHeight: 6,
              backgroundColor: AppColors.stroke,
              color: accent,
            ),
          ),
        ],
      ),
    );
  }

  Widget _questionResult(Paper paper, ExamAttempt attempt, QuestionItem q) {
    final answer = attempt.answers[q.id];
    final awarded = answer?.awardedMarks;
    final accent = accentFor(paper.subjectId);
    final correct = q.type == QuestionType.mcq;
    final gotIt = awarded != null && awarded >= q.marks;

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: AppCard(
        padding: EdgeInsets.zero,
        child: Theme(
          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            tilePadding: const EdgeInsets.symmetric(horizontal: 14),
            childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
            leading: Icon(
              gotIt ? Icons.check_circle : Icons.radio_button_unchecked,
              size: 19,
              color: gotIt ? AppColors.success : AppColors.textSecondary,
            ),
            title: Row(
              children: [
                Text(q.number,
                    style: TextStyle(
                        fontSize: 12, fontWeight: FontWeight.w800, color: accent)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(q.prompt,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 11.5, height: 1.35)),
                ),
              ],
            ),
            subtitle: Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Wrap(
                spacing: 6,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    '${(awarded ?? 0).toStringAsFixed((awarded ?? 0) % 1 == 0 ? 0 : 1)} / ${q.marks}'
                    '${answer?.aiMarked == true ? '  - AI marked' : ''}'
                    '${answer?.manuallyMarked == true ? '  - manual' : ''}',
                    style: const TextStyle(fontSize: 10.5, color: AppColors.textSecondary),
                  ),
                  Pill(
                    TopicScoring.topicOf(q),
                    color: AppColors.consumer,
                  ),
                ],
              ),
            ),
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _label('Your answer'),
                    const SizedBox(height: 3),
                    Text(
                      correct
                          ? (answer?.selectedIndex == null
                              ? 'No option selected.'
                              : 'Option ${String.fromCharCode(65 + answer!.selectedIndex!)}: '
                                  '${q.options[answer.selectedIndex!]}')
                          : ((answer?.text.trim().isEmpty ?? true)
                              ? 'No answer given.'
                              : answer!.text),
                      style: const TextStyle(fontSize: 12, height: 1.45),
                    ),
                    if (correct) ...[
                      const SizedBox(height: 8),
                      Text(
                        'Correct option: ${q.correctIndex == null ? '-' : String.fromCharCode(65 + q.correctIndex!)}',
                        style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: answer?.selectedIndex == q.correctIndex
                                ? AppColors.success
                                : AppColors.danger),
                      ),
                    ],
                    const SizedBox(height: 10),
                    _label('Memo'),
                    const SizedBox(height: 3),
                    Text(q.memo.answer,
                        style: const TextStyle(
                            fontSize: 11.5,
                            color: AppColors.textSecondary,
                            height: 1.45)),
                    if (q.memo.rubric.isNotEmpty) ...[
                      const SizedBox(height: 5),
                      ...q.memo.rubric.map((tick) => Padding(
                            padding: const EdgeInsets.only(bottom: 2),
                            child: Text('-  $tick',
                                style: const TextStyle(
                                    fontSize: 10.5,
                                    color: AppColors.textSecondary,
                                    height: 1.35)),
                          )),
                    ],
                    if ((answer?.feedback ?? '').isNotEmpty) ...[
                      const SizedBox(height: 8),
                      _label('Feedback'),
                      const SizedBox(height: 3),
                      Text(answer!.feedback,
                          style: const TextStyle(fontSize: 11.5, height: 1.45)),
                    ],
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        OutlinedButton.icon(
                          onPressed: () => _manualMark(paper, attempt, q),
                          icon: const Icon(Icons.edit_outlined, size: 15),
                          label: const Text('Adjust mark'),
                          style: OutlinedButton.styleFrom(
                              minimumSize: const Size(0, 36),
                              textStyle: const TextStyle(fontSize: 11.5)),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _label(String text) => Text(
        text.toUpperCase(),
        style: const TextStyle(
          fontSize: 9,
          letterSpacing: 0.6,
          fontWeight: FontWeight.w700,
          color: AppColors.textSecondary,
        ),
      );
}
