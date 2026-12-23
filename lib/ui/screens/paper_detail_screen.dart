import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../ai/thinking.dart';
import '../../core/theme.dart';
import '../../core/utils.dart';
import '../../data/caps_data.dart';
import '../../data/models.dart';
import '../../state/providers.dart';
import '../helpers.dart';
import '../widgets/common.dart';
import '../widgets/thinking_panel.dart';
import 'thinking_review_screen.dart';

class PaperDetailScreen extends ConsumerStatefulWidget {
  const PaperDetailScreen({super.key, required this.paperId});

  final String paperId;

  @override
  ConsumerState<PaperDetailScreen> createState() => _PaperDetailScreenState();
}

class _PaperDetailScreenState extends ConsumerState<PaperDetailScreen> {
  bool _busy = false;
  String _busyLabel = '';
  ThinkingTracker? _tracker;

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

  Future<void> _moderate(Paper paper) async {
    final spec = CapsData.paper(paper.subjectId, paper.paperNumber);
    if (spec == null) return;
    if (_busy) return;
    final settings = ref.read(settingsProvider);
    final tracker = ThinkingTracker(
      kind: 'review',
      subjectId: paper.subjectId,
      subjectName: CapsData.subjectName(paper.subjectId),
      paperNumber: paper.paperNumber,
      paperTitle: paper.title,
      model: settings.reviewerModel,
      budgetMinutes: settings.aiBudgetMinutes,
      requestTimeoutSeconds: 150,
    );
    setState(() {
      _busy = true;
      _busyLabel = 'Moderating paper...';
      _tracker = tracker;
    });
    final db = ref.read(databaseProvider);
    try {
      final report = await ref.read(reviewerProvider).review(paper, spec, tracker: tracker);
      final updated = paper.copyWith(
        status: report.approved ? 'approved' : 'needs_review',
        moderation: report,
      );
      await db.savePaper(updated);
      tracker.finish(
        status: report.approved ? GenerationStatus.complete : GenerationStatus.partial,
        summary: report.summary,
        paperId: paper.id,
        approved: report.approved,
        moderationScore: report.score,
      );
      await db.saveLog(tracker.toLog());
      ref.invalidate(paperLogsProvider(widget.paperId));
      ref.invalidate(recentLogsProvider);
      ref.invalidate(paperProvider(widget.paperId));
      ref.invalidate(subjectPapersProvider(paper.subjectId));
      ref.invalidate(dashboardProvider);
      if (mounted) {
        showSnack(
          context,
          report.approved
              ? 'Moderation passed with ${report.score}/100.'
              : 'Moderation score ${report.score}/100. Review the issues.',
          error: !report.approved,
        );
      }
    } catch (e) {
      tracker.finish(status: GenerationStatus.failed, error: '$e', paperId: paper.id);
      await db.saveLog(tracker.toLog());
      if (mounted) showSnack(context, 'Moderation failed: $e', error: true);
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

  Future<void> _applyFixes(Paper paper, ModerationReport report) async {
    final spec = CapsData.paper(paper.subjectId, paper.paperNumber);
    if (spec == null) return;
    await _run('Applying moderator fixes...', () async {
      final fixed = await ref.read(reviewerProvider).applyFixes(paper, report, spec);
      final saved = fixed.copyWith(
        id: paper.id,
        status: 'needs_review',
        moderation: report,
      );
      await ref.read(databaseProvider).savePaper(saved);
      ref.invalidate(paperProvider(widget.paperId));
      ref.invalidate(subjectPapersProvider(paper.subjectId));
      if (mounted) showSnack(context, 'Fixes applied. Run moderation again to approve.');
    });
  }

  Future<void> _export(Paper paper, String kind) async {
    final pdf = ref.read(pdfServiceProvider);
    await _run('Building PDF...', () async {
      final file = switch (kind) {
        'memo' => await pdf.memo(paper),
        _ => await pdf.examPaper(paper),
      };
      if (mounted) {
        showSnack(context, 'Saved to ${file.path}');
        await pdf.share(file, subject: paper.title);
      }
    });
  }

  Future<void> _delete(Paper paper) async {
    final ok = await confirm(
      context,
      title: 'Delete paper?',
      message: 'This removes the paper and its marking guideline from this phone. '
          'Attempts that used it stay in your history.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!ok) return;
    await ref.read(databaseProvider).deletePaper(paper.id);
    ref.invalidate(subjectPapersProvider(paper.subjectId));
    ref.invalidate(dashboardProvider);
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _start(Paper paper, ExamMode mode) async {
    if (mode == ExamMode.exam) {
      final settings = ref.read(settingsProvider);
      final ok = await confirm(
        context,
        title: 'Start timed exam?',
        message: 'You get ${AppUtils.formatDuration(paper.durationMinutes + settings.extraTimeMinutes)}. '
            'The timer cannot be paused. Answers save as you type, and the paper '
            'submits automatically when time is up. Integrity monitoring is on.',
        confirmLabel: 'Start exam',
      );
      if (!ok) return;
    }
    if (!mounted) return;
    await startExamSession(context, ref, paper, mode);
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(paperProvider(widget.paperId));
    return Scaffold(
      appBar: AppBar(
        title: const Text('Paper'),
        actions: [
          async.value == null
              ? const SizedBox()
              : PopupMenuButton<String>(
                  onSelected: (value) {
                    final paper = async.value!;
                    if (value == 'delete') _delete(paper);
                    if (value == 'paper') _export(paper, 'paper');
                    if (value == 'memo') _export(paper, 'memo');
                  },
                  itemBuilder: (context) => [
                    const PopupMenuItem(value: 'paper', child: Text('Export exam paper PDF')),
                    const PopupMenuItem(value: 'memo', child: Text('Export memo PDF')),
                    if (!async.value!.isSample)
                      const PopupMenuItem(value: 'delete', child: Text('Delete paper')),
                  ],
                ),
        ],
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: ErrorBanner('$e')),
        data: (paper) {
          if (paper == null) {
            return const EmptyState(
              icon: Icons.description_outlined,
              title: 'Paper not found',
              message: 'This paper was deleted.',
            );
          }
          return _buildBody(paper);
        },
      ),
      bottomNavigationBar: async.value == null
          ? null
          : SafeArea(
              minimum: const EdgeInsets.fromLTRB(16, 8, 16, 14),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _busy ? null : () => _start(async.value!, ExamMode.practice),
                      icon: const Icon(Icons.fitness_center, size: 17),
                      label: const Text('Practice'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: FilledButton.icon(
                      onPressed: _busy ? null : () => _start(async.value!, ExamMode.exam),
                      icon: const Icon(Icons.timer_outlined, size: 18),
                      label: const Text('Start timed exam'),
                      style: FilledButton.styleFrom(
                        backgroundColor: accentFor(async.value!.subjectId),
                        foregroundColor: AppColors.background,
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _buildBody(Paper paper) {
    final subject = CapsData.subjectOrThrow(paper.subjectId);
    final accent = accentFor(paper.subjectId);
    final spec = subject.paper(paper.paperNumber);
    final report = paper.moderation;
    final aiReady = ref.watch(settingsProvider).aiReady;
    final logs =
        ref.watch(paperLogsProvider(widget.paperId)).value ?? const <GenerationLog>[];

    return Stack(
      children: [
        ListView(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
          children: [
            AppCard(
              accent: accent,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(paper.title,
                      style: const TextStyle(
                          fontSize: 17, fontWeight: FontWeight.w800, height: 1.3)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      Pill('${paper.totalMarks} marks', color: accent),
                      Pill(AppUtils.formatDuration(paper.durationMinutes),
                          color: AppColors.textSecondary),
                      Pill('${paper.questionCount} questions',
                          color: AppColors.textSecondary),
                      if (paper.isSample)
                        const Pill('Built-in sample', color: AppColors.mathsLit)
                      else if (paper.isApproved)
                        const Pill('Approved', color: AppColors.success)
                      else
                        const Pill('Not approved', color: AppColors.warning),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text('${paper.session} ${paper.year} - ${paper.difficulty}',
                      style: const TextStyle(
                          fontSize: 11.5, color: AppColors.textSecondary)),
                  if (paper.notes != null && paper.notes!.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(paper.notes!,
                        style: const TextStyle(
                            fontSize: 11.5,
                            color: AppColors.textSecondary,
                            height: 1.4)),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 14),
            if (spec != null) ...[
              SectionHeader('Structure'),
              AppCard(
                child: Column(
                  children: spec.sections.map((section) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 5),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(section.title,
                                style: const TextStyle(fontSize: 12.5)),
                          ),
                          Text('${section.marks} marks',
                              style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textSecondary)),
                        ],
                      ),
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: 14),
            ],
            if (_tracker != null) ...[
              ThinkingPanel(
                tracker: _tracker!,
                accent: AppColors.info,
                title: _busyLabel.isEmpty ? 'Moderator is working' : _busyLabel,
              ),
              const SizedBox(height: 16),
            ],
            SectionHeader(
              'Moderation',
              action: aiReady
                  ? TextButton(
                      onPressed: _busy ? null : () => _moderate(paper),
                      child: Text(report == null ? 'Run review' : 'Review again'),
                    )
                  : null,
            ),
            if (report == null)
              AppCard(
                child: Row(
                  children: [
                    const Icon(Icons.fact_check_outlined,
                        color: AppColors.textSecondary, size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        aiReady
                            ? 'This paper has not been moderated yet. A paper is only '
                                'approved after review.'
                            : 'Add an AI endpoint in Settings to review generated papers. '
                                'Built-in samples are pre-approved.',
                        style: const TextStyle(
                            fontSize: 11.5, color: AppColors.textSecondary, height: 1.4),
                      ),
                    ),
                  ],
                ),
              )
            else
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        ProgressRing(
                          value: report.score / 100,
                          size: 54,
                          strokeWidth: 6,
                          color: report.score >= 70 ? AppColors.success : AppColors.warning,
                          center: Text('${report.score}',
                              style: const TextStyle(
                                  fontSize: 14, fontWeight: FontWeight.w800)),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                report.approved ? 'Approved by moderation' : 'Needs changes',
                                style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: report.approved
                                        ? AppColors.success
                                        : AppColors.warning),
                              ),
                              const SizedBox(height: 3),
                              Text(report.summary,
                                  style: const TextStyle(
                                      fontSize: 11.5,
                                      color: AppColors.textSecondary,
                                      height: 1.4)),
                            ],
                          ),
                        ),
                      ],
                    ),
                    if (report.issues.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      ...report.issues.take(8).map((issue) => Padding(
                            padding: const EdgeInsets.only(bottom: 7),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Pill(issue.severity, color: _severityColor(issue.severity)),
                                const SizedBox(width: 7),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(issue.detail,
                                          style: const TextStyle(
                                              fontSize: 11.5, height: 1.35)),
                                      if (issue.suggestion.isNotEmpty)
                                        Text('Fix: ${issue.suggestion}',
                                            style: const TextStyle(
                                                fontSize: 10.5,
                                                color: AppColors.textSecondary,
                                                height: 1.35)),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          )),
                    ],
                    if (aiReady && !report.approved && report.issues.isNotEmpty)
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: _busy ? null : () => _applyFixes(paper, report),
                          icon: const Icon(Icons.auto_fix_high, size: 17),
                          label: const Text('Apply moderator fixes with AI'),
                        ),
                      ),
                  ],
                ),
              ),
            if (logs.isNotEmpty) ...[
              const SizedBox(height: 16),
              SectionHeader('AI run history',
                  subtitle: 'Open a record to see stages, checks, tokens and limits'),
              ...logs.take(4).map((log) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: AppCard(
                      padding: const EdgeInsets.all(12),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => ThinkingReviewScreen(logId: log.id),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            log.status == GenerationStatus.complete
                                ? Icons.check_circle_outline
                                : Icons.history,
                            size: 18,
                            color: log.status == GenerationStatus.complete
                                ? AppColors.success
                                : AppColors.warning,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${log.kind == 'mark' ? 'AI marking' : log.kind == 'review' ? 'Moderator review' : 'Paper generation'} - ${log.statusLabel}',
                                  style: const TextStyle(
                                      fontSize: 12, fontWeight: FontWeight.w600),
                                ),
                                Text(
                                  '${AppUtils.formatDateTime(DateTime.fromMillisecondsSinceEpoch(log.startedAtMs))} - '
                                  '${log.elapsedSeconds ~/ 60}m ${log.elapsedSeconds % 60}s - '
                                  '${log.totalTokens} tokens',
                                  style: const TextStyle(
                                      fontSize: 10.5, color: AppColors.textSecondary),
                                ),
                              ],
                            ),
                          ),
                          const Icon(Icons.chevron_right,
                              size: 18, color: AppColors.textSecondary),
                        ],
                      ),
                    ),
                  )),
            ],
            const SizedBox(height: 16),
            SectionHeader('Paper content'),
            ...paper.sections.map((section) => AppCard(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(section.title,
                                style: const TextStyle(
                                    fontSize: 13, fontWeight: FontWeight.w700)),
                          ),
                          Text('${section.marks} marks',
                              style: const TextStyle(
                                  fontSize: 11,
                                  color: AppColors.textSecondary)),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text('${section.questions.length} questions',
                          style: const TextStyle(
                              fontSize: 11, color: AppColors.textSecondary)),
                    ],
                  ),
                )),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _busy ? null : () => _export(paper, 'paper'),
                    icon: const Icon(Icons.picture_as_pdf, size: 17),
                    label: const Text('Paper PDF'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _busy ? null : () => _export(paper, 'memo'),
                    icon: const Icon(Icons.fact_check_outlined, size: 17),
                    label: const Text('Memo PDF'),
                  ),
                ),
              ],
            ),
          ],
        ),
        if (_busy)
          Positioned.fill(
            child: Container(
              color: AppColors.background.withValues(alpha: 0.75),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const CircularProgressIndicator(),
                    const SizedBox(height: 12),
                    Text(_busyLabel,
                        style: const TextStyle(
                            fontSize: 12.5, color: AppColors.textSecondary)),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }

  Color _severityColor(String severity) {
    switch (severity.toLowerCase()) {
      case 'critical':
        return AppColors.danger;
      case 'major':
        return AppColors.warning;
      default:
        return AppColors.info;
    }
  }
}
