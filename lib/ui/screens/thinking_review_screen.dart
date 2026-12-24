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
import 'generator_screen.dart';
import 'paper_detail_screen.dart';

/// Reopens the full record of one AI run: stages with times, reasoning the
/// provider sent, the moderator report, the checks, the repairs and totals.
class ThinkingReviewScreen extends ConsumerStatefulWidget {
  const ThinkingReviewScreen({super.key, required this.logId});

  final String logId;

  @override
  ConsumerState<ThinkingReviewScreen> createState() => _ThinkingReviewScreenState();
}

class _ThinkingReviewScreenState extends ConsumerState<ThinkingReviewScreen> {
  bool _busy = false;

  Future<void> _approve(GenerationLog log, Paper paper) async {
    if (_busy) return;
    final ok = await confirm(
      context,
      title: 'Approve this paper?',
      message: 'You take responsibility for the content. Matric Mock checks marks and '
          'structure, but a teacher should still read the paper before learners use it.',
      confirmLabel: 'Approve',
    );
    if (!ok) return;
    setState(() => _busy = true);
    try {
      await ref.read(databaseProvider).savePaper(paper.copyWith(status: 'approved'));
      ref.invalidate(paperProvider(paper.id));
      ref.invalidate(paperLogsProvider(paper.id));
      ref.invalidate(subjectPapersProvider(paper.subjectId));
      if (mounted) showSnack(context, 'Paper approved.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _export(GenerationLog log, Paper? paper) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final pdf = ref.read(pdfServiceProvider);
      final file = await pdf.thinkingReport(log, paper: paper);
      if (mounted) {
        showSnack(context, 'Saved to ${file.path}');
        await pdf.share(file, subject: 'AI run record');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(thinkingLogProvider(widget.logId));
    return Scaffold(
      appBar: AppBar(
        title: const Text('Thinking review'),
        actions: [
          IconButton(
            onPressed: _busy
                ? null
                : () async {
                    final log = async.value;
                    if (log == null) return;
                    final paper = log.paperId == null
                        ? null
                        : await ref.read(paperProvider(log.paperId!).future);
                    await _export(log, paper);
                  },
            icon: const Icon(Icons.picture_as_pdf_outlined),
            tooltip: 'Export PDF',
          ),
        ],
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Could not load the record: $e')),
        data: (log) {
          if (log == null) {
            return const EmptyState(
              icon: Icons.history_toggle_off,
              title: 'Record not found',
              message: 'This AI run record is no longer on the phone.',
            );
          }
          final paperAsync =
              log.paperId == null ? null : ref.watch(paperProvider(log.paperId!));
          final paper = paperAsync?.value;
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 34),
            children: _body(log, paper),
          );
        },
      ),
    );
  }

  List<Widget> _body(GenerationLog log, Paper? paper) {
    final accent = accentFor(log.subjectId);
    final spec = CapsData.paper(log.subjectId, log.paperNumber);
    final checks = log.checks.isNotEmpty
        ? log.checks
        : (paper != null && spec != null ? GenerationLog.paperChecks(paper, spec) : <GenCheck>[]);
    final report = paper?.moderation;
    final statusColor = log.status == GenerationStatus.complete
        ? AppColors.success
        : log.status == GenerationStatus.failed
            ? AppColors.danger
            : AppColors.warning;

    return [
      AppCard(
        accent: accent,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(log.paperTitle.isEmpty ? log.subjectName : log.paperTitle,
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                ),
                Pill(log.statusLabel, color: statusColor),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              '${log.subjectName} - Paper ${log.paperNumber} - '
              '${AppUtils.formatDateTime(DateTime.fromMillisecondsSinceEpoch(log.startedAtMs))}',
              style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
            ),
            if (log.summary.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(log.summary, style: const TextStyle(fontSize: 12, height: 1.4)),
            ],
            if (log.partialNote.isNotEmpty) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.warning.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.warning.withValues(alpha: 0.4)),
                ),
                child: Text(log.partialNote,
                    style: const TextStyle(fontSize: 11, height: 1.4)),
              ),
            ],
            if (log.error.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(log.error,
                  style: const TextStyle(fontSize: 10.5, color: AppColors.danger)),
            ],
          ],
        ),
      ),
      const SizedBox(height: 14),
      const SectionHeader('Time and limits',
          subtitle: 'What this run was allowed to use, and what it used'),
      AppCard(
        child: Column(
          children: [
            _row('Time budget', '${log.budgetMinutes} min'),
            _row('Time used', '${log.elapsedSeconds ~/ 60} min ${log.elapsedSeconds % 60} s'),
            _row('Per-request timeout', '${log.requestTimeoutSeconds} s'),
            _row('Requests sent', '${log.requests}'),
            _row('Retries', '${log.retries}'),
            _row('Repair passes', '${log.attempts > 1 ? log.attempts - 1 : 0}'),
            _row('Model used', log.model.isEmpty ? 'not recorded' : log.model),
            if (log.reviewerModel.isNotEmpty) _row('Reviewer model', log.reviewerModel),
            _row('Tokens', '${log.promptTokens} in, ${log.completionTokens} out '
                '(${log.totalTokens} total)'),
          ],
        ),
      ),
      const SizedBox(height: 14),
      const SectionHeader('Stage timeline', subtitle: 'Each step with its start time and length'),
      AppCard(child: _timeline(log)),
      const SizedBox(height: 14),
      const SectionHeader('Reasoning',
          subtitle: 'Only what the provider sent. Nothing is invented.'),
      AppCard(
        child: log.reasoningFromProvider && log.reasoningSummary.trim().isNotEmpty
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Pill('Summary, not verbatim chain-of-thought',
                      color: AppColors.consumer),
                  const SizedBox(height: 8),
                  Text(log.reasoningSummary,
                      style: const TextStyle(fontSize: 11, height: 1.45)),
                ],
              )
            : Text(
                'This provider sent no reasoning text for this run. Matric Mock shows '
                'content and stages only, and does not invent reasoning.\n\n'
                'Some endpoints offer a reasoning field. When it is present it appears '
                'here with a clear label.',
                style: const TextStyle(
                    fontSize: 11.5, height: 1.45, color: AppColors.textSecondary),
              ),
      ),
      const SizedBox(height: 14),
      const SectionHeader('Checks', subtitle: 'Mark totals and CAPS structure, on this phone'),
      AppCard(
        child: checks.isEmpty
            ? const Text('No checks were recorded for this run.',
                style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary))
            : Column(
                children: checks
                    .map((c) => Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                c.passed ? Icons.check_circle : Icons.cancel,
                                size: 16,
                                color: c.passed ? AppColors.success : AppColors.danger,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(c.name,
                                        style: const TextStyle(
                                            fontSize: 12, fontWeight: FontWeight.w600)),
                                    if (c.detail.isNotEmpty)
                                      Text(c.detail,
                                          style: const TextStyle(
                                              fontSize: 10.5,
                                              color: AppColors.textSecondary,
                                              height: 1.3)),
                                  ],
                                ),
                              ),
                              Text(c.passed ? 'PASS' : 'FAIL',
                                  style: TextStyle(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w800,
                                      color: c.passed
                                          ? AppColors.success
                                          : AppColors.danger)),
                            ],
                          ),
                        ))
                    .toList(),
              ),
      ),
      const SizedBox(height: 14),
      const SectionHeader('Moderator report'),
      AppCard(
        child: report == null
            ? Text(
                log.kind == 'mark'
                    ? 'AI marking does not use the moderator.'
                    : 'No moderator report is stored for this paper. Run a review on the '
                        'paper to add one.',
                style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Pill('${report.score}/100',
                          color: report.score >= 70 ? AppColors.success : AppColors.warning),
                      const SizedBox(width: 8),
                      Pill(report.approved ? 'Approved' : 'Needs changes',
                          color: report.approved ? AppColors.success : AppColors.warning),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(report.summary, style: const TextStyle(fontSize: 11.5, height: 1.4)),
                  if (report.issues.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    ...report.issues.take(8).map((issue) => Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Pill(issue.severity,
                                  color: issue.severity.toLowerCase() == 'critical'
                                      ? AppColors.danger
                                      : issue.severity.toLowerCase() == 'major'
                                          ? AppColors.warning
                                          : AppColors.info),
                              const SizedBox(width: 7),
                              Expanded(
                                child: Text(
                                  issue.suggestion.isEmpty
                                      ? issue.detail
                                      : '${issue.detail} Fix: ${issue.suggestion}',
                                  style: const TextStyle(fontSize: 11, height: 1.35),
                                ),
                              ),
                            ],
                          ),
                        )),
                  ],
                ],
              ),
      ),
      const SizedBox(height: 14),
      const SectionHeader('What the app repaired'),
      AppCard(
        child: log.repairs.isEmpty
            ? const Text('Nothing needed repair.',
                style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary))
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: log.repairs
                    .map((r) => Padding(
                          padding: const EdgeInsets.only(bottom: 5),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Icon(Icons.auto_fix_high,
                                  size: 13, color: AppColors.info),
                              const SizedBox(width: 6),
                              Expanded(
                                  child: Text(r,
                                      style: const TextStyle(fontSize: 11, height: 1.35))),
                            ],
                          ),
                        ))
                    .toList(),
              ),
      ),
      const SizedBox(height: 14),
      const SectionHeader('Web searches used'),
      AppCard(
        child: log.webSearches.isEmpty
            ? const Text('No web search was used.',
                style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary))
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: log.webSearches
                    .map((q) => Padding(
                          padding: const EdgeInsets.only(bottom: 5),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Icon(Icons.travel_explore,
                                  size: 13, color: AppColors.info),
                              const SizedBox(width: 6),
                              Expanded(
                                  child: Text(q,
                                      style: const TextStyle(fontSize: 11, height: 1.35))),
                            ],
                          ),
                        ))
                    .toList(),
              ),
      ),
      const SizedBox(height: 18),
      if (paper != null)
        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: _busy || paper.isApproved ? null : () => _approve(log, paper),
                icon: const Icon(Icons.verified_outlined, size: 18),
                label: Text(paper.isApproved ? 'Approved' : 'Approve'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _busy
                    ? null
                    : () => Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => PaperDetailScreen(paperId: paper.id),
                        )),
                icon: const Icon(Icons.edit_outlined, size: 17),
                label: const Text('Edit'),
              ),
            ),
          ],
        ),
      const SizedBox(height: 8),
      Row(
        children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: _busy
                  ? null
                  : () => Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) => GeneratorScreen(
                          subjectId: log.subjectId,
                          paperNumber: log.paperNumber,
                        ),
                      )),
              icon: const Icon(Icons.refresh, size: 17),
              label: const Text('Regenerate'),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: OutlinedButton.icon(
              onPressed: _busy ? null : () => _export(log, paper),
              icon: const Icon(Icons.picture_as_pdf, size: 17),
              label: const Text('PDF'),
            ),
          ),
        ],
      ),
      const SizedBox(height: 14),
      const Text(
        'This record is a log of one AI run. It is not a DBE document and it is not '
        'proof that the paper is correct. Check the paper before learners use it.',
        style: TextStyle(fontSize: 10.5, color: AppColors.textSecondary, height: 1.4),
      ),
    ];
  }

  Widget _row(String label, String value) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(
          children: [
            Expanded(
              child: Text(label,
                  style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary)),
            ),
            Text(value,
                style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600)),
          ],
        ),
      );

  Widget _timeline(GenerationLog log) {
    final spans = log.stages;
    if (spans.isEmpty) {
      return const Text('No stages were recorded.',
          style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary));
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: spans.map((s) {
        final start = DateTime.fromMillisecondsSinceEpoch(s.startedAtMs);
        final startLabel = '${start.hour.toString().padLeft(2, '0')}:'
            '${start.minute.toString().padLeft(2, '0')}:'
            '${start.second.toString().padLeft(2, '0')}';
        final secs = s.durationMs(log.finishedAtMs == 0 ? null : log.finishedAtMs) / 1000;
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                margin: const EdgeInsets.only(top: 4),
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: s.endedAtMs == null
                      ? AppColors.info
                      : (s.stage == GenStage.stopped
                          ? (log.status == GenerationStatus.failed
                              ? AppColors.danger
                              : AppColors.warning)
                          : (log.status == GenerationStatus.failed &&
                                  s.stage == GenStage.checkingMarks
                              ? AppColors.danger
                              : AppColors.success)),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(s.label,
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                    if (s.note != null && s.note!.isNotEmpty)
                      Text(s.note!,
                          style: const TextStyle(
                              fontSize: 10.5, color: AppColors.textSecondary, height: 1.3)),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(startLabel,
                      style: const TextStyle(fontSize: 10, color: AppColors.textSecondary)),
                  Text('${secs.toStringAsFixed(1)} s',
                      style: const TextStyle(fontSize: 10, color: AppColors.textSecondary)),
                ],
              ),
            ],
          ),
        );
      }).toList(),
    );
  }
}
