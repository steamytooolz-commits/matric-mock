import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme.dart';
import '../../core/utils.dart';
import '../../data/caps_data.dart';
import '../../data/models.dart';
import '../../state/providers.dart';
import '../widgets/common.dart';
import 'generator_screen.dart';
import 'paper_detail_screen.dart';

class PaperLibraryScreen extends ConsumerWidget {
  const PaperLibraryScreen({
    super.key,
    required this.subjectId,
    required this.paperNumber,
  });

  final String subjectId;
  final int paperNumber;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final subject = CapsData.subjectOrThrow(subjectId);
    final spec = subject.paper(paperNumber);
    final accent = accentFor(subjectId);
    final async = ref.watch(subjectPapersProvider(subjectId));

    return Scaffold(
      appBar: AppBar(
        title: Text('${subject.shortName} ${spec?.label ?? 'Paper'}'),
        actions: [
          IconButton(
            tooltip: 'Generate a new paper',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => GeneratorScreen(
                  subjectId: subjectId,
                  paperNumber: paperNumber,
                ),
              ),
            ),
            icon: const Icon(Icons.auto_awesome),
          ),
        ],
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: ErrorBanner('Could not load papers: $e')),
        data: (papers) {
          final filtered = papers.where((p) => p.paperNumber == paperNumber).toList();
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 30),
            children: [
              if (spec != null)
                AppCard(
                  accent: accent,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(spec.title,
                              style: const TextStyle(
                                  fontSize: 14, fontWeight: FontWeight.w700)),
                          const Spacer(),
                          Pill('${spec.totalMarks} marks', color: accent),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${AppUtils.formatDuration(spec.durationMinutes)} - '
                        '${spec.sections.length} sections',
                        style: const TextStyle(
                            fontSize: 11.5, color: AppColors.textSecondary),
                      ),
                      if (spec.notes.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(spec.notes,
                            style: const TextStyle(
                                fontSize: 11.5,
                                color: AppColors.textSecondary,
                                height: 1.45)),
                      ],
                    ],
                  ),
                ),
              const SizedBox(height: 16),
              SectionHeader(
                'Available papers',
                subtitle: filtered.isEmpty
                    ? 'No papers yet'
                    : '${filtered.length} paper${filtered.length == 1 ? '' : 's'} in your library',
              ),
              if (filtered.isEmpty)
                EmptyState(
                  icon: Icons.library_books_outlined,
                  title: 'No paper for this one yet',
                  message: 'Generate a full CAPS paper with AI. It is checked for marks '
                      'and structure before it is saved.',
                  action: FilledButton.icon(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => GeneratorScreen(
                          subjectId: subjectId,
                          paperNumber: paperNumber,
                        ),
                      ),
                    ),
                    icon: const Icon(Icons.auto_awesome, size: 18),
                    label: const Text('Generate paper'),
                  ),
                ),
              ...filtered.map((paper) => _paperTile(context, ref, paper, accent)),
            ],
          );
        },
      ),
    );
  }

  Widget _paperTile(BuildContext context, WidgetRef ref, Paper paper, Color accent) {
    final reports = paper.moderation;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AppCard(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => PaperDetailScreen(paperId: paper.id)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(paper.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 13.5, fontWeight: FontWeight.w700, height: 1.3)),
                ),
                const SizedBox(width: 8),
                if (paper.isSample)
                  const Pill('Built-in', color: AppColors.mathsLit)
                else if (paper.isApproved)
                  const Pill('Approved', color: AppColors.success)
                else
                  Pill(
                    reports == null ? 'Draft' : 'Needs review',
                    color: AppColors.warning,
                  ),
              ],
            ),
            const SizedBox(height: 7),
            Row(
              children: [
                Text('${paper.session} ${paper.year}',
                    style: const TextStyle(
                        fontSize: 11, color: AppColors.textSecondary)),
                const SizedBox(width: 12),
                Text('${paper.totalMarks} marks',
                    style: const TextStyle(
                        fontSize: 11, color: AppColors.textSecondary)),
                const SizedBox(width: 12),
                Text('${paper.questionCount} questions',
                    style: const TextStyle(
                        fontSize: 11, color: AppColors.textSecondary)),
                if (reports != null) ...[
                  const Spacer(),
                  Text('Moderation ${reports.score}/100',
                      style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: reports.score >= 70
                              ? AppColors.success
                              : AppColors.warning)),
                ],
              ],
            ),
            if (paper.notes != null && paper.notes!.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(paper.notes!,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 10.5, color: AppColors.textSecondary, height: 1.35)),
            ],
          ],
        ),
      ),
    );
  }
}
