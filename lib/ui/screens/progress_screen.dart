import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme.dart';
import '../../core/utils.dart';
import '../../data/caps_data.dart';
import '../../data/models.dart';
import '../../state/providers.dart';
import '../widgets/common.dart';
import 'about_screen.dart';
import 'results_screen.dart';

class ProgressScreen extends ConsumerWidget {
  const ProgressScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dashboard = ref.watch(dashboardProvider);
    final attempts = ref.watch(allAttemptsProvider);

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
            const SizedBox(height: 12),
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
                    child: _metric('Streak', '${stats.streakDays} days',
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
            SectionHeader('Subject readiness'),
            ...data.readiness.map((r) {
              final accent = accentFor(r.subject.id);
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: AppCard(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 74,
                        child: Text(r.subject.shortName,
                            style: const TextStyle(
                                fontSize: 12, fontWeight: FontWeight.w600)),
                      ),
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(3),
                          child: LinearProgressIndicator(
                            value: r.readiness / 100,
                            minHeight: 7,
                            backgroundColor: AppColors.stroke,
                            color: accent,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      SizedBox(
                        width: 44,
                        child: Text(
                          r.average == null ? 'new' : '${r.average!.round()}%',
                          textAlign: TextAlign.right,
                          style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: r.average == null
                                  ? AppColors.textSecondary
                                  : AppColors.textPrimary),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
            const SizedBox(height: 14),
            SectionHeader('Badges'),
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
                        'reports attached to them. It cannot be undone.'),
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
                }
              },
            ),
          ],
        );
      },
    );
  }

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
