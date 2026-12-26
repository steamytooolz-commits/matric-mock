import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme.dart';
import '../../core/utils.dart';
import '../../data/caps_data.dart';
import '../../data/models.dart';
import '../../services/progress_analytics.dart';
import '../../state/providers.dart';
import '../helpers.dart';
import '../widgets/common.dart';
import 'about_screen.dart';
import 'results_screen.dart';
import 'revision_screen.dart';
import 'subjects_screen.dart';
import 'weak_areas_screen.dart';

class ProgressScreen extends ConsumerWidget {
  const ProgressScreen({super.key});

  Future<void> _exportHistory(BuildContext context, WidgetRef ref, String kind) async {
    final attempts = (ref.read(submittedAttemptsProvider).value ?? <ExamAttempt>[])
        .where((a) => a.submitted)
        .toList();
    if (attempts.isEmpty) {
      showSnack(context, 'No marked attempts to export yet.');
      return;
    }
    final pdf = ref.read(pdfServiceProvider);
    try {
      final File file = kind == 'pdf'
          ? await pdf.attemptHistoryPdf(attempts)
          : await pdf.attemptHistoryCsv(attempts);
      if (context.mounted) showSnack(context, 'Saved to ${file.path}');
      await pdf.share(
        file,
        subject: 'Matric Mock attempt history',
        mimeType: kind == 'pdf' ? 'application/pdf' : 'text/csv',
      );
    } catch (e) {
      if (context.mounted) showSnack(context, 'Export failed: $e', error: true);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dashboard = ref.watch(dashboardProvider);
    final attempts = ref.watch(allAttemptsProvider);
    final progressAsync = ref.watch(progressDashboardProvider);
    final weakAsync = ref.watch(weakAreasProvider);
    final dueAsync = ref.watch(dueRevisionCardsProvider);

    return dashboard.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: ErrorBanner('$e')),
      data: (data) {
        final stats = data.stats;
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          children: [
            const Text('Progress',
                style: TextStyle(
                    fontSize: 22, fontWeight: FontWeight.w800, letterSpacing: -0.4)),
            const SizedBox(height: 4),
            const Text(
              'Marks per subject and per paper, your weakest topics and your revision bank.',
              style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary, height: 1.4),
            ),
            const SizedBox(height: 12),
            progressAsync.when(
              loading: () => const Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (e, _) => ErrorBanner('Could not load progress: $e'),
              data: (progress) => _progressOverview(context, ref, progress),
            ),
            const SizedBox(height: 14),
            const SectionHeader('Study coach', subtitle: 'Weak areas and revision'),
            Row(
              children: [
                Expanded(
                  child: _coachCard(
                    context,
                    icon: Icons.insights_outlined,
                    title: 'Weak areas',
                    color: AppColors.warning,
                    subtitle: weakAsync.when(
                      loading: () => 'Loading...',
                      error: (_, _) => 'Topic scores',
                      data: (rows) {
                        if (rows.isEmpty) return 'No topic scores yet';
                        return '${rows.length} topic${rows.length == 1 ? '' : 's'} tracked - '
                            'lowest ${rows.first.percentage.round()}%';
                      },
                    ),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const WeakAreasScreen()),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _coachCard(
                    context,
                    icon: Icons.style_outlined,
                    title: 'Revision',
                    color: AppColors.consumer,
                    subtitle: dueAsync.when(
                      loading: () => 'Loading...',
                      error: (_, _) => 'Revision bank',
                      data: (due) => due.isEmpty
                          ? 'Nothing due today'
                          : '${due.length} card${due.length == 1 ? '' : 's'} due today',
                    ),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const RevisionScreen()),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: const LinearGradient(
                            colors: [AppColors.english, AppColors.consumer],
                          ),
                        ),
                        child: Center(
                          child: Text('${stats.level}',
                              style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white)),
                        ),
                      ),
                      const SizedBox(width: 11),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Level ${stats.level}',
                                style: const TextStyle(
                                    fontSize: 15, fontWeight: FontWeight.w800)),
                            Text('${stats.xp} XP in total',
                                style: const TextStyle(
                                    fontSize: 11, color: AppColors.textSecondary)),
                          ],
                        ),
                      ),
                      Text('${stats.unlockedBadges}/${stats.badges.length} badges',
                          style: const TextStyle(
                              fontSize: 10.5, color: AppColors.textSecondary)),
                    ],
                  ),
                  const SizedBox(height: 12),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: stats.xpIntoLevel / stats.xpForNextLevel,
                      minHeight: 8,
                      backgroundColor: AppColors.stroke,
                      color: AppColors.english,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    '${stats.xpForNextLevel - stats.xpIntoLevel} XP to level ${stats.level + 1}',
                    style: const TextStyle(
                        fontSize: 10, color: AppColors.textSecondary),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                    child: _metric('Streak', '${data.streakDays} days',
                        Icons.local_fire_department, AppColors.tourism)),
                const SizedBox(width: 8),
                Expanded(
                    child: _metric('Mock exams', '${stats.examsDone}',
                        Icons.assignment_turned_in_outlined, AppColors.english)),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                    child: _metric('Average', '${stats.average.toStringAsFixed(1)}%',
                        Icons.percent, AppColors.mathsLit)),
                const SizedBox(width: 8),
                Expanded(
                    child: _metric('Time studied',
                        AppUtils.formatDuration(stats.totalMinutes),
                        Icons.hourglass_bottom, AppColors.consumer)),
              ],
            ),
            const SizedBox(height: 18),
            const SectionHeader('Progress by subject and paper',
                subtitle: 'Attempts, latest mark, best mark, average and trend'),
            progressAsync.when(
              loading: () => const SizedBox.shrink(),
              error: (_, _) => const SizedBox.shrink(),
              data: (progress) {
                if (progress.isEmpty) {
                  return const EmptyState(
                    icon: Icons.insights_outlined,
                    title: 'No marks yet',
                    message: 'Finish a sample paper or a topic drill to see your marks here.',
                  );
                }
                return Column(
                  children: progress.subjects.map(_subjectProgress).toList(),
                );
              },
            ),
            const SizedBox(height: 14),
            const SectionHeader('Badges'),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              childAspectRatio: 3.1,
              children: stats.badges.map((badge) {
                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    color: badge.unlocked
                        ? AppColors.warning.withValues(alpha: 0.09)
                        : AppColors.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: badge.unlocked
                          ? AppColors.warning.withValues(alpha: 0.4)
                          : AppColors.stroke,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        badge.unlocked ? Icons.military_tech : Icons.lock_outline,
                        size: 18,
                        color: badge.unlocked
                            ? AppColors.warning
                            : AppColors.textSecondary,
                      ),
                      const SizedBox(width: 7),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(badge.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    fontSize: 11.5, fontWeight: FontWeight.w700)),
                            Text(badge.description,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    fontSize: 9, color: AppColors.textSecondary)),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 18),
            SectionHeader('Session history',
                subtitle: 'Tap a session to open its marks'),
            attempts.when(
              loading: () => const Center(
                  child: Padding(
                padding: EdgeInsets.all(20),
                child: CircularProgressIndicator(),
              )),
              error: (e, _) => ErrorBanner('$e'),
              data: (list) {
                if (list.isEmpty) {
                  return const EmptyState(
                    icon: Icons.history,
                    title: 'No sessions yet',
                    message: 'Your exam and practice history will appear here.',
                  );
                }
                return Column(
                  children: list.map((a) => _attemptRow(context, a)).toList(),
                );
              },
            ),
            const SizedBox(height: 16),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.info_outline, color: AppColors.textSecondary),
              title: const Text('About Matric Mock',
                  style: TextStyle(fontSize: 13)),
              trailing: const Icon(Icons.chevron_right, color: AppColors.textSecondary),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const AboutScreen()),
              ),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.delete_sweep_outlined, color: AppColors.danger),
              title: const Text('Clear all attempts',
                  style: TextStyle(fontSize: 13, color: AppColors.danger)),
              subtitle: const Text('Papers and settings are kept',
                  style: TextStyle(fontSize: 10.5, color: AppColors.textSecondary)),
              onTap: () async {
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (dialogContext) => AlertDialog(
                    backgroundColor: AppColors.surface,
                    title: const Text('Clear all attempts?'),
                    content: const Text(
                        'This deletes every exam and practice result, plus the integrity '
                        'reports and topic scores attached to them. It cannot be undone.'),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.of(dialogContext).pop(false),
                        child: const Text('Cancel'),
                      ),
                      FilledButton(
                        style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
                        onPressed: () => Navigator.of(dialogContext).pop(true),
                        child: const Text('Delete'),
                      ),
                    ],
                  ),
                );
                if (ok == true) {
                  final db = ref.read(databaseProvider);
                  final toDelete = ref.read(allAttemptsProvider).value ?? <ExamAttempt>[];
                  for (final attempt in toDelete) {
                    await db.deleteAttempt(attempt.id);
                  }
                  ref.invalidate(dashboardProvider);
                  ref.invalidate(allAttemptsProvider);
                  ref.invalidate(submittedAttemptsProvider);
                  ref.invalidate(progressDashboardProvider);
                  ref.invalidate(topicResultsProvider);
                  ref.invalidate(weakAreasProvider);
                  ref.invalidate(revisionBankProvider);
                  ref.invalidate(dueRevisionCardsProvider);
                }
              },
            ),
          ],
        );
      },
    );
  }

  Widget _progressOverview(BuildContext context, WidgetRef ref, ProgressDashboard progress) {
    if (progress.isEmpty) {
      return AppCard(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
        child: EmptyState(
          icon: Icons.insights_outlined,
          title: 'Your progress starts here',
          message: 'Finish a sample paper or a topic drill. Your marks, best scores, '
              'averages and trend lines will show here.',
          action: OutlinedButton.icon(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const SubjectsScreen()),
            ),
            icon: const Icon(Icons.menu_book_outlined, size: 17),
            label: const Text('Browse papers'),
          ),
        ),
      );
    }
    final average = progress.overallAverage ?? 0;
    return Column(
      children: [
        AppCard(
          child: Row(
            children: [
              ProgressRing(
                value: average / 100,
                size: 78,
                strokeWidth: 8,
                color: AppColors.success,
                center: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text('${average.round()}%',
                        style: const TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w800)),
                    const Text('overall',
                        style: TextStyle(
                            fontSize: 8, color: AppColors.textSecondary)),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Overall average',
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 3),
                    Text(
                      '${progress.attemptCount} marked attempt${progress.attemptCount == 1 ? '' : 's'} - '
                      '${progress.subjects.length} subject${progress.subjects.length == 1 ? '' : 's'} - '
                      '${progress.paperCount} paper${progress.paperCount == 1 ? '' : 's'}',
                      style: const TextStyle(
                          fontSize: 11, color: AppColors.textSecondary, height: 1.35),
                    ),
                    const SizedBox(height: 8),
                    TrendLine(
                      values: progress.overallTrend.length > 16
                          ? progress.overallTrend.sublist(progress.overallTrend.length - 16)
                          : progress.overallTrend,
                      color: AppColors.success,
                      width: 130,
                      height: 30,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => _exportHistory(context, ref, 'pdf'),
                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 42)),
                icon: const Icon(Icons.picture_as_pdf, size: 17),
                label: const Text('History PDF', style: TextStyle(fontSize: 12)),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => _exportHistory(context, ref, 'csv'),
                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 42)),
                icon: const Icon(Icons.table_chart_outlined, size: 17),
                label: const Text('History CSV', style: TextStyle(fontSize: 12)),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _coachCard(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
    required VoidCallback onTap,
  }) {
    return AppCard(
      padding: const EdgeInsets.all(13),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(height: 8),
          Text(title,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
          const SizedBox(height: 2),
          Text(subtitle,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                  fontSize: 10.5, color: AppColors.textSecondary, height: 1.3)),
        ],
      ),
    );
  }

  Widget _subjectProgress(SubjectProgress subject) {
    final accent = accentFor(subject.subject.id);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AppCard(
        accent: accent,
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(subject.subject.shortName,
                          style: const TextStyle(
                              fontSize: 14, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 2),
                      Text(
                        '${subject.attempts} attempt${subject.attempts == 1 ? '' : 's'} - '
                        'latest ${_pct(subject.latestMark)} - best ${_pct(subject.bestMark)} - '
                        'average ${_pct(subject.averagePercentage)}',
                        style: const TextStyle(
                            fontSize: 10.5, color: AppColors.textSecondary, height: 1.35),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(_pct(subject.averagePercentage),
                        style: TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w800, color: accent)),
                    const SizedBox(height: 2),
                    TrendLine(values: subject.trend, color: accent, width: 64, height: 22),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 10),
            const Divider(height: 1),
            const SizedBox(height: 8),
            ...subject.papers.map((paper) => Padding(
                  padding: const EdgeInsets.only(bottom: 9),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  paper.paperNumber > 0
                                      ? '${paper.label} - ${paper.title}'
                                      : paper.label,
                                  style: const TextStyle(
                                      fontSize: 11.5, fontWeight: FontWeight.w700),
                                ),
                                const SizedBox(height: 3),
                                Wrap(
                                  spacing: 10,
                                  runSpacing: 2,
                                  children: [
                                    _miniStat('Attempts', '${paper.attempts}'),
                                    _miniStat('Latest', _pct(paper.latestMark)),
                                    _miniStat('Best', _pct(paper.bestMark)),
                                    _miniStat('Average', _pct(paper.averagePercentage)),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 6),
                          TrendLine(
                              values: paper.trend, color: accent, width: 52, height: 20),
                        ],
                      ),
                    ],
                  ),
                )),
          ],
        ),
      ),
    );
  }

  String _pct(double? value) => value == null ? '-' : '${value.round()}%';

  Widget _miniStat(String label, String value) => Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: '$label ',
              style: const TextStyle(fontSize: 10, color: AppColors.textSecondary),
            ),
            TextSpan(
              text: value,
              style: const TextStyle(
                  fontSize: 10.5, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
            ),
          ],
        ),
      );

  Widget _metric(String label, String value, IconData icon, Color color) {
    return AppCard(
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(value,
                    style: const TextStyle(
                        fontSize: 14.5, fontWeight: FontWeight.w800)),
                Text(label,
                    style: const TextStyle(
                        fontSize: 10, color: AppColors.textSecondary)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _attemptRow(BuildContext context, ExamAttempt attempt) {
    final subject = CapsData.subject(attempt.subjectId);
    final accent = accentFor(attempt.subjectId);
    final submitted = attempt.submitted;
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: AppCard(
        padding: const EdgeInsets.all(12),
        onTap: submitted
            ? () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => ResultsScreen(attemptId: attempt.id)),
                )
            : null,
        child: Row(
          children: [
            Icon(
              attempt.mode == ExamMode.exam ? Icons.timer_outlined : Icons.fitness_center,
              size: 16,
              color: accent,
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(subject?.shortName ?? 'Practice',
                      style: const TextStyle(
                          fontSize: 12, fontWeight: FontWeight.w600)),
                  Text(
                    '${attempt.paperTitle} - ${AppUtils.formatDate(DateTime.fromMillisecondsSinceEpoch(attempt.startedAtMs))}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 9.5, color: AppColors.textSecondary),
                  ),
                  if (attempt.failedByProctor) ...[
                    const SizedBox(height: 4),
                    Text(
                      'FAILED BY AI PROCTOR: ${attempt.proctor!.reasonLine}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 9.5,
                          color: AppColors.danger,
                          fontWeight: FontWeight.w600,
                          height: 1.3),
                    ),
                  ],
                ],
              ),
            ),
            if (submitted && attempt.failedByProctor)
              const Pill('FAILED BY PROCTOR', color: AppColors.danger)
            else if (submitted)
              Text('${attempt.percentage.toStringAsFixed(0)}%',
                  style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: accent))
            else
              const Pill('Open', color: AppColors.warning),
          ],
        ),
      ),
    );
  }
}
