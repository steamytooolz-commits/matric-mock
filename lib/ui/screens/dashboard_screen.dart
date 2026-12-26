import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme.dart';
import '../../core/utils.dart';
import '../../data/caps_data.dart';
import '../../data/models.dart';
import '../../data/settings.dart';
import '../../state/providers.dart';
import '../helpers.dart';
import '../widgets/common.dart';
import 'results_screen.dart';
import 'revision_screen.dart';
import 'subject_detail_screen.dart';
import 'subjects_screen.dart';
import 'weak_areas_screen.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key, required this.onSelectTab});

  final ValueChanged<int> onSelectTab;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(dashboardProvider);
    final settings = ref.watch(settingsProvider);

    return async.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: ErrorBanner('Could not load your dashboard: $error'),
        ),
      ),
      data: (data) {
        final name = settings.learnerName.trim().isEmpty ? 'Matric learner' : settings.learnerName;
        final overall = _overallReadiness(data);
        return RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(dashboardProvider);
            await ref.read(dashboardProvider.future);
          },
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Hello, $name',
                            style: const TextStyle(
                                fontSize: 22, fontWeight: FontWeight.w800, letterSpacing: -0.4)),
                        const SizedBox(height: 3),
                        Text(
                          '${settings.grade}th grade - ${AppUtils.formatDate(DateTime.now())}',
                          style: const TextStyle(
                              fontSize: 12.5, color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  ProgressRing(
                    value: overall / 100,
                    size: 58,
                    strokeWidth: 6,
                    color: AppColors.success,
                    center: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text('${overall.round()}%',
                            style: const TextStyle(
                                fontSize: 13, fontWeight: FontWeight.w800)),
                        const Text('ready',
                            style: TextStyle(
                                fontSize: 7.5, color: AppColors.textSecondary)),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _countdownCard(context, ref, data),
              if (data.activeAttempt != null) ...[
                const SizedBox(height: 12),
                _resumeCard(context, ref, data.activeAttempt!),
              ],
              const SizedBox(height: 14),
              AppCard(
                padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
                child: Row(
                  children: [
                    Expanded(
                      child: StatTile(
                        value: '${data.streakDays}',
                        label: 'day streak',
                        icon: Icons.local_fire_department,
                        color: AppColors.tourism,
                      ),
                    ),
                    _divider(),
                    Expanded(
                      child: StatTile(
                        value: '${data.stats.examsDone}',
                        label: 'mock exams',
                        icon: Icons.assignment_turned_in_outlined,
                        color: AppColors.english,
                      ),
                    ),
                    _divider(),
                    Expanded(
                      child: StatTile(
                        value: '${data.stats.average.toStringAsFixed(0)}%',
                        label: 'average',
                        icon: Icons.percent,
                        color: AppColors.mathsLit,
                      ),
                    ),
                    _divider(),
                    Expanded(
                      child: StatTile(
                        value: 'Lv ${data.stats.level}',
                        label: '${data.stats.xp} XP',
                        icon: Icons.bolt,
                        color: AppColors.consumer,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              _dailyGoalCard(data, settings),
              const SizedBox(height: 20),
              SectionHeader(
                'Readiness',
                subtitle: 'Average score per subject',
                action: TextButton(
                  onPressed: () => onSelectTab(1),
                  child: const Text('All subjects'),
                ),
              ),
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: 1.55,
                children: data.readiness.map((r) {
                  final accent = accentFor(r.subject.id);
                  return AppCard(
                    accent: accent,
                    padding: const EdgeInsets.all(12),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => SubjectDetailScreen(subjectId: r.subject.id),
                      ),
                    ),
                    child: Row(
                      children: [
                        ProgressRing(
                          value: r.readiness / 100,
                          size: 46,
                          strokeWidth: 5,
                          color: accent,
                          center: Text(
                            r.average == null ? '-' : '${r.average!.round()}',
                            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(r.subject.shortName,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                      fontSize: 12.5, fontWeight: FontWeight.w700)),
                              const SizedBox(height: 3),
                              Text('${r.papersDone} exams',
                                  style: const TextStyle(
                                      fontSize: 10.5, color: AppColors.textSecondary)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 20),
              SectionHeader('Quick actions'),
              Row(
                children: [
                  Expanded(
                    child: _quickAction(
                      context,
                      icon: Icons.insights_outlined,
                      label: 'Weak areas',
                      color: AppColors.warning,
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const WeakAreasScreen()),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _quickAction(
                      context,
                      icon: Icons.style_outlined,
                      label: data.dueRevisionCount > 0
                          ? 'Revision (${data.dueRevisionCount})'
                          : 'Revision',
                      color: AppColors.consumer,
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const RevisionScreen()),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _quickAction(
                      context,
                      icon: Icons.fitness_center,
                      label: 'Topic drill',
                      color: AppColors.mathsLit,
                      onTap: () => onSelectTab(2),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _quickAction(
                      context,
                      icon: Icons.auto_awesome,
                      label: 'New paper',
                      color: AppColors.english,
                      onTap: () => _pickSubject(context, (subject) {
                        Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => SubjectDetailScreen(subjectId: subject.id),
                        ));
                      }),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 22),
              SectionHeader(
                'Recent sessions',
                action: TextButton(
                  onPressed: () => onSelectTab(3),
                  child: const Text('See all'),
                ),
              ),
              if (data.recent.isEmpty)
                AppCard(
                  child: Column(
                    children: [
                      const Icon(Icons.play_circle_outline,
                          size: 36, color: AppColors.textSecondary),
                      const SizedBox(height: 8),
                      const Text('No sessions yet',
                          style: TextStyle(fontWeight: FontWeight.w700)),
                      const SizedBox(height: 4),
                      const Text(
                        'Open a subject and start a built-in sample paper. It works with no AI key.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton(
                        onPressed: () => onSelectTab(1),
                        child: const Text('Browse papers'),
                      ),
                    ],
                  ),
                )
              else
                ...data.recent.map((attempt) => _attemptTile(context, ref, attempt)),
              const SizedBox(height: 22),
              SectionHeader('Badges'),
              SizedBox(
                height: 88,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: data.stats.badges.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (context, i) {
                    final badge = data.stats.badges[i];
                    return Container(
                      width: 104,
                      padding: const EdgeInsets.all(9),
                      decoration: BoxDecoration(
                        color: badge.unlocked
                            ? AppColors.warning.withValues(alpha: 0.09)
                            : AppColors.surface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: badge.unlocked
                              ? AppColors.warning.withValues(alpha: 0.35)
                              : AppColors.stroke,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            badge.unlocked ? Icons.military_tech : Icons.lock_outline,
                            size: 18,
                            color: badge.unlocked
                                ? AppColors.warning
                                : AppColors.textSecondary,
                          ),
                          const Spacer(),
                          Text(badge.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontSize: 11.5, fontWeight: FontWeight.w700)),
                          Text(badge.description,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontSize: 9, color: AppColors.textSecondary, height: 1.2)),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  double _overallReadiness(DashboardData data) {
    final values = data.readiness.where((r) => r.average != null).map((r) => r.average!).toList();
    if (values.isEmpty) return 0;
    return values.reduce((a, b) => a + b) / values.length;
  }

  Widget _dailyGoalCard(DashboardData data, AppSettings settings) {
    final goal = settings.dailyGoal;
    final today = data.todayActivities;
    final done = today >= goal;
    final progress = goal <= 0 ? 0.0 : (today / goal).clamp(0.0, 1.0);
    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.local_fire_department, size: 18, color: AppColors.tourism),
                    const SizedBox(width: 5),
                    Text('${data.streakDays} day streak',
                        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  done
                      ? 'Daily goal reached today. Well done.'
                      : 'Daily goal: $today of $goal activities today',
                  style: const TextStyle(
                      fontSize: 11.5, color: AppColors.textSecondary, height: 1.35),
                ),
                const SizedBox(height: 2),
                const Text(
                  'Exams, drills and revision checks all count. Set the goal in Settings.',
                  style: TextStyle(fontSize: 10, color: AppColors.textSecondary, height: 1.3),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          ProgressRing(
            value: progress,
            size: 58,
            strokeWidth: 6,
            color: done ? AppColors.success : AppColors.tourism,
            center: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text('$today/$goal',
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
                const Text('today',
                    style: TextStyle(fontSize: 7.5, color: AppColors.textSecondary)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _divider() => Container(width: 1, height: 34, color: AppColors.stroke);

  Widget _countdownCard(BuildContext context, WidgetRef ref, DashboardData data) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: const LinearGradient(
          colors: [Color(0xFF1B2A4A), Color(0xFF122031)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(color: AppColors.english.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  data.daysToNovember == 0 ? 'November is here' : 'NSC November exams',
                  style: const TextStyle(
                      fontSize: 11.5,
                      color: AppColors.textSecondary,
                      letterSpacing: 0.4,
                      fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 4),
                Text(
                  data.daysToNovember == 0
                      ? 'Good luck with your papers'
                      : '${data.daysToNovember} days to go',
                  style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, height: 1.15),
                ),
                const SizedBox(height: 6),
                Text(
                  '${data.stats.totalMinutes} minutes practised - '
                  '${data.stats.unlockedBadges} badges unlocked',
                  style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          FilledButton.icon(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const SubjectsScreen()),
            ),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.english,
              foregroundColor: const Color(0xFF06121F),
              minimumSize: const Size(0, 42),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              textStyle: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
            ),
            icon: const Icon(Icons.play_arrow_rounded, size: 18),
            label: const Text('Practise'),
          ),
        ],
      ),
    );
  }

  Widget _resumeCard(BuildContext context, WidgetRef ref, ExamAttempt attempt) {
    final subject = CapsData.subject(attempt.subjectId);
    final accent = accentFor(attempt.subjectId);
    return AppCard(
      accent: AppColors.warning,
      onTap: () => resumeExamSession(context, ref, attempt),
      child: Row(
        children: [
          Icon(Icons.play_circle_fill, color: AppColors.warning, size: 30),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Exam in progress',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                Text(
                  '${subject?.shortName ?? 'Paper'} - ${attempt.paperTitle}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
          Pill('Resume', color: accent),
        ],
      ),
    );
  }

  Widget _quickAction(
    BuildContext context, {
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return AppCard(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
      onTap: onTap,
      child: Column(
        children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(height: 7),
          Text(label,
              style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
              textAlign: TextAlign.center),
        ],
      ),
    );
  }

  Widget _attemptTile(BuildContext context, WidgetRef ref, ExamAttempt attempt) {
    final subject = CapsData.subject(attempt.subjectId);
    final accent = accentFor(attempt.subjectId);
    final submitted = attempt.submitted;
    final score = submitted ? '${attempt.percentage.toStringAsFixed(0)}%' : 'In progress';
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: AppCard(
        padding: const EdgeInsets.all(12),
        onTap: submitted
            ? () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => ResultsScreen(attemptId: attempt.id)),
                )
            : () => resumeExamSession(context, ref, attempt),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(
                attempt.mode == ExamMode.exam ? Icons.timer_outlined : Icons.fitness_center,
                color: accent,
                size: 19,
              ),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(subject?.shortName ?? 'Paper',
                      style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 2),
                  Text(
                    '${attempt.mode == ExamMode.exam ? 'Exam' : 'Practice'} - '
                    '${AppUtils.formatDate(DateTime.fromMillisecondsSinceEpoch(attempt.startedAtMs))}',
                    style: const TextStyle(fontSize: 10.5, color: AppColors.textSecondary),
                  ),
                  if (attempt.failedByProctor) ...[
                    const SizedBox(height: 3),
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
            else
              Text(score,
                  style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: submitted ? accent : AppColors.warning)),
          ],
        ),
      ),
    );
  }

  Future<void> _pickSubject(
      BuildContext context, ValueChanged<SubjectSpec> onPicked) async {
    final subject = await showModalBottomSheet<SubjectSpec>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetContext) => Padding(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 26),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                    color: AppColors.stroke, borderRadius: BorderRadius.circular(4)),
              ),
            ),
            const SizedBox(height: 14),
            const Text('Choose a subject',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
            ...CapsData.subjects.map((s) => ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: CircleAvatar(
                    radius: 16,
                    backgroundColor: accentFor(s.id).withValues(alpha: 0.15),
                    child: Icon(Icons.book_outlined, size: 16, color: accentFor(s.id)),
                  ),
                  title: Text(s.name, style: const TextStyle(fontSize: 13.5)),
                  onTap: () => Navigator.of(sheetContext).pop(s),
                )),
          ],
        ),
      ),
    );
    if (subject != null) onPicked(subject);
  }
}
