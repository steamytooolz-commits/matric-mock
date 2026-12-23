import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme.dart';
import '../../data/caps_data.dart';
import '../../state/providers.dart';
import '../widgets/common.dart';
import 'subject_detail_screen.dart';

class SubjectsScreen extends ConsumerWidget {
  const SubjectsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dashboard = ref.watch(dashboardProvider);
    final readiness = <String, double?>{};
    dashboard.whenData((data) {
      for (final r in data.readiness) {
        readiness[r.subject.id] = r.average;
      }
    });

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: [
        const Text('Your subjects',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, letterSpacing: -0.4)),
        const SizedBox(height: 4),
        const Text(
          'Four CAPS subjects, with the official paper structures and mark totals.',
          style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
        ),
        const SizedBox(height: 16),
        ...CapsData.subjects.map((subject) {
          final accent = accentFor(subject.id);
          final average = readiness[subject.id];
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: AppCard(
              accent: accent,
              padding: const EdgeInsets.all(16),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => SubjectDetailScreen(subjectId: subject.id),
                ),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      Container(
                        width: 46,
                        height: 46,
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(Icons.menu_book_outlined, color: accent, size: 23),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(subject.name,
                                style: const TextStyle(
                                    fontSize: 15, fontWeight: FontWeight.w700)),
                            const SizedBox(height: 3),
                            Text(subject.blurb,
                                style: const TextStyle(
                                    fontSize: 11.5, color: AppColors.textSecondary)),
                          ],
                        ),
                      ),
                      ProgressRing(
                        value: (average ?? 0) / 100,
                        size: 50,
                        strokeWidth: 5,
                        color: accent,
                        center: Text(
                          average == null ? '-' : '${average.round()}%',
                          style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: subject.papers
                        .map((p) => Pill(
                              '${p.label}: ${p.totalMarks} marks',
                              color: accent,
                            ))
                        .toList(),
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }
}
