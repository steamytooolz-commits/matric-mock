import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme.dart';
import '../../data/caps_data.dart';
import '../../state/providers.dart';
import '../widgets/common.dart';
import 'flashcards_screen.dart';
import 'practice_session_screen.dart';

class PracticeHubScreen extends ConsumerWidget {
  const PracticeHubScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: [
        const Text('Practice',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, letterSpacing: -0.4)),
        const SizedBox(height: 4),
        const Text(
          'Short, untimed topic drills with instant feedback. Pausing is allowed here.',
          style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
        ),
        const SizedBox(height: 16),
        ...CapsData.subjects.map((subject) {
          final accent = accentFor(subject.id);
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: AppCard(
              accent: accent,
              padding: const EdgeInsets.all(15),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(Icons.fitness_center, color: accent, size: 20),
                      ),
                      const SizedBox(width: 11),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(subject.shortName,
                                style: const TextStyle(
                                    fontSize: 14.5, fontWeight: FontWeight.w700)),
                            Text('${subject.topics.length} topics',
                                style: const TextStyle(
                                    fontSize: 11, color: AppColors.textSecondary)),
                          ],
                        ),
                      ),
                      FilledButton(
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => PracticeSessionScreen(subjectId: subject.id),
                          ),
                        ),
                        style: FilledButton.styleFrom(
                          backgroundColor: accent,
                          foregroundColor: AppColors.background,
                          minimumSize: const Size(0, 38),
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          textStyle: const TextStyle(
                              fontSize: 12, fontWeight: FontWeight.w700),
                        ),
                        child: const Text('Drill'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 11),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: subject.topics
                        .take(6)
                        .map((t) => GestureDetector(
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => PracticeSessionScreen(
                                    subjectId: subject.id,
                                    initialTopic: t,
                                  ),
                                ),
                              ),
                              child: Pill(t, color: accent),
                            ))
                        .toList(),
                  ),
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => FlashcardsScreen(subjectId: subject.id),
                        ),
                      ),
                      icon: const Icon(Icons.style_outlined, size: 15),
                      label: const Text('Flashcards and formula sheet',
                          style: TextStyle(fontSize: 11.5)),
                    ),
                  ),
                ],
              ),
            ),
          );
        }),
        const SizedBox(height: 4),
        AppCard(
          child: Row(
            children: [
              const Icon(Icons.timer_outlined, size: 20, color: AppColors.mathsLit),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Extra time for concessions is set in Settings '
                  '(${ref.watch(settingsProvider).extraTimeMinutes} minutes). '
                  'It applies to timed exams only.',
                  style: const TextStyle(
                      fontSize: 11.5, color: AppColors.textSecondary, height: 1.4),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
