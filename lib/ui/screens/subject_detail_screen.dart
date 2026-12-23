import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme.dart';
import '../../core/utils.dart';
import '../../data/caps_data.dart';
import '../../state/providers.dart';
import '../widgets/common.dart';
import 'flashcards_screen.dart';
import 'generator_screen.dart';
import 'paper_library_screen.dart';
import 'practice_session_screen.dart';

class SubjectDetailScreen extends ConsumerWidget {
  const SubjectDetailScreen({super.key, required this.subjectId});

  final String subjectId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final subject = CapsData.subjectOrThrow(subjectId);
    final accent = accentFor(subject.id);
    final papers = ref.watch(subjectPapersProvider(subjectId));
    final readiness = ref.watch(dashboardProvider).value?.readiness
        .where((r) => r.subject.id == subjectId)
        .firstOrNull;

    return Scaffold(
      appBar: AppBar(title: Text(subject.shortName)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 30),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              gradient: LinearGradient(
                colors: [accent.withValues(alpha: 0.2), AppColors.surface],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              border: Border.all(color: accent.withValues(alpha: 0.3)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(subject.name,
                          style: const TextStyle(
                              fontSize: 20, fontWeight: FontWeight.w800, height: 1.2)),
                      const SizedBox(height: 5),
                      Text(subject.blurb,
                          style: const TextStyle(
                              fontSize: 12, color: AppColors.textSecondary)),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 6,
                        children: [
                          Pill('${subject.papers.length} papers', color: accent),
                          Pill(
                              '${readiness?.attempts ?? 0} sessions',
                              color: AppColors.textSecondary),
                        ],
                      ),
                    ],
                  ),
                ),
                ProgressRing(
                  value: (readiness?.average ?? 0) / 100,
                  size: 70,
                  color: accent,
                  center: Text(
                    readiness?.average == null
                        ? 'New'
                        : '${readiness!.average!.round()}%',
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          SectionHeader('Exam papers',
              subtitle: 'Official marks and duration per paper'),
          papers.when(
            loading: () => const Center(
                child: Padding(
              padding: EdgeInsets.all(24),
              child: CircularProgressIndicator(),
            )),
            error: (e, _) => ErrorBanner('Could not load papers: $e'),
            data: (allPapers) {
              return Column(
                children: subject.papers.map((spec) {
                  final count = allPapers.where((p) => p.paperNumber == spec.number).length;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: AppCard(
                      padding: const EdgeInsets.all(14),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => PaperLibraryScreen(
                            subjectId: subject.id,
                            paperNumber: spec.number,
                          ),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(spec.label,
                                  style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                      color: accent)),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(spec.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                        fontSize: 13.5, fontWeight: FontWeight.w700)),
                              ),
                              if (spec.isPractical)
                                const Pill('Practical', color: AppColors.tourism),
                            ],
                          ),
                          const SizedBox(height: 7),
                          Row(
                            children: [
                              _meta(Icons.timer_outlined,
                                  AppUtils.formatDuration(spec.durationMinutes)),
                              const SizedBox(width: 14),
                              _meta(Icons.stacked_bar_chart, '${spec.totalMarks} marks'),
                              const SizedBox(width: 14),
                              _meta(Icons.folder_outlined, '$count paper${count == 1 ? '' : 's'}'),
                            ],
                          ),
                          const SizedBox(height: 9),
                          ...spec.sections.take(4).map((s) => Padding(
                                padding: const EdgeInsets.only(bottom: 3),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(s.title,
                                          style: const TextStyle(
                                              fontSize: 11.5,
                                              color: AppColors.textSecondary)),
                                    ),
                                    Text('${s.marks}',
                                        style: const TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w700,
                                            color: AppColors.textSecondary)),
                                  ],
                                ),
                              )),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton(
                                  onPressed: () => Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) => GeneratorScreen(
                                        subjectId: subject.id,
                                        paperNumber: spec.number,
                                      ),
                                    ),
                                  ),
                                  style: OutlinedButton.styleFrom(
                                      minimumSize: const Size(0, 40)),
                                  child: const Text('Generate with AI',
                                      style: TextStyle(fontSize: 12)),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: FilledButton(
                                  onPressed: () => Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) => PaperLibraryScreen(
                                        subjectId: subject.id,
                                        paperNumber: spec.number,
                                      ),
                                    ),
                                  ),
                                  style: FilledButton.styleFrom(
                                    backgroundColor: accent,
                                    foregroundColor: AppColors.background,
                                    minimumSize: const Size(0, 40),
                                    textStyle: const TextStyle(
                                        fontSize: 12, fontWeight: FontWeight.w700),
                                  ),
                                  child: const Text('Open papers'),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              );
            },
          ),
          const SizedBox(height: 12),
          SectionHeader('Study tools'),
          Row(
            children: [
              Expanded(
                child: _tool(
                  context,
                  icon: Icons.fitness_center,
                  title: 'Topic drill',
                  subtitle: 'Untimed, instant feedback',
                  color: accent,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => PracticeSessionScreen(subjectId: subject.id),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _tool(
                  context,
                  icon: Icons.style_outlined,
                  title: 'Flashcards',
                  subtitle: 'Cards and formula sheet',
                  color: AppColors.consumer,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => FlashcardsScreen(subjectId: subject.id),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          SectionHeader('Topics'),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: subject.topics
                .map((t) => Chip(
                      label: Text(t),
                      backgroundColor: AppColors.surface,
                    ))
                .toList(),
          ),
        ],
      ),
    );
  }

  Widget _meta(IconData icon, String text) => Row(
        children: [
          Icon(icon, size: 13, color: AppColors.textSecondary),
          const SizedBox(width: 4),
          Text(text,
              style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
        ],
      );

  Widget _tool(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
    required VoidCallback onTap,
  }) {
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(height: 8),
          Text(title,
              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
          Text(subtitle,
              style: const TextStyle(fontSize: 10.5, color: AppColors.textSecondary)),
        ],
      ),
    );
  }
}
