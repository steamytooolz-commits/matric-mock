import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../ai/ai_client.dart';
import '../../ai/thinking.dart';
import '../../core/theme.dart';
import '../../data/caps_data.dart';
import '../../data/coach_models.dart';
import '../../data/models.dart';
import '../../services/topic_practice_builder.dart';
import '../../state/providers.dart';
import '../helpers.dart';
import '../widgets/common.dart';
import '../widgets/thinking_panel.dart';

/// Study / weak-areas page. Lists the topics with the lowest score and builds
/// a short practice paper from the chosen topics only.
class WeakAreasScreen extends ConsumerStatefulWidget {
  const WeakAreasScreen({super.key});

  @override
  ConsumerState<WeakAreasScreen> createState() => _WeakAreasScreenState();
}

class _WeakAreasScreenState extends ConsumerState<WeakAreasScreen> {
  final Set<String> _selected = {};
  bool _busy = false;
  String _status = '';
  ThinkingTracker? _tracker;

  String _key(TopicPerformance row) => '${row.subjectId}|${row.topic}';

  Future<void> _practise(List<TopicPerformance> rows) async {
    if (_busy) return;
    final chosen = rows.where((r) => _selected.contains(_key(r))).toList();
    if (chosen.isEmpty) {
      showSnack(context, 'Choose at least one topic first.');
      return;
    }
    final subjectIds = chosen.map((c) => c.subjectId).toSet();
    if (subjectIds.length > 1) {
      showSnack(context, 'Choose topics from one subject for one practice paper.', error: true);
      return;
    }
    final subject = CapsData.subject(subjectIds.first);
    if (subject == null) return;
    final topics = chosen.map((c) => c.topic).toList();
    final papers = chosen
        .map((c) => TopicPracticeBuilder.paperNumberForTopic(subject, c.topic))
        .toSet();
    if (papers.length > 1) {
      showSnack(context, 'Choose topics from one paper (for example Paper 1 topics only).',
          error: true);
      return;
    }
    final spec = subject.paper(papers.first);
    if (spec == null) return;

    final settings = ref.read(settingsProvider);
    final db = ref.read(databaseProvider);

    if (settings.aiReady) {
      final tracker = ThinkingTracker(
        kind: 'generate',
        subjectId: subject.id,
        subjectName: subject.name,
        paperNumber: spec.number,
        paperTitle: '${subject.shortName} practice: ${topics.join(', ')}',
        model: settings.setterModel,
        budgetMinutes: settings.aiBudgetMinutes,
        requestTimeoutSeconds: 150,
      );
      setState(() {
        _busy = true;
        _status = 'Planning the practice paper...';
        _tracker = tracker;
      });
      try {
        final outcome = await ref.read(examSetterProvider).generatePractice(
              subject: subject,
              spec: spec,
              topics: topics,
              targetMarks: TopicPracticeBuilder.defaultTargetMarks,
              tracker: tracker,
              onStatus: (status) {
                if (mounted) setState(() => _status = status);
              },
            );
        await db.savePaper(outcome.paper);
        tracker.paperId = outcome.paper.id;
        await db.saveLog(tracker.toLog());
        ref.invalidate(subjectPapersProvider(subject.id));
        ref.invalidate(recentLogsProvider);
        ref.invalidate(dashboardProvider);
        if (!mounted) return;
        setState(() {
          _busy = false;
          _tracker = null;
          _status = '';
          _selected.clear();
        });
        await startExamSession(context, ref, outcome.paper, ExamMode.practice);
      } on AiException catch (e) {
        if (!tracker.finished) {
          tracker.finish(
            status: GenerationStatus.failed,
            summary: 'The practice paper did not finish.',
            error: e.message,
          );
        }
        await db.saveLog(tracker.toLog());
        ref.invalidate(recentLogsProvider);
        if (mounted) {
          setState(() {
            _busy = false;
            _tracker = null;
            _status = '';
          });
          showSnack(context, e.message, error: true);
        }
      } catch (e) {
        if (!tracker.finished) {
          tracker.finish(
            status: GenerationStatus.failed,
            summary: 'The practice paper did not finish.',
            error: '$e',
          );
        }
        await db.saveLog(tracker.toLog());
        ref.invalidate(recentLogsProvider);
        if (mounted) {
          setState(() {
            _busy = false;
            _tracker = null;
            _status = '';
          });
          showSnack(context, 'Practice paper failed: $e', error: true);
        }
      }
      return;
    }

    // No AI key: build the short paper from topic-tagged sample questions.
    final paper = TopicPracticeBuilder.buildFromSamples(
      subject: subject,
      spec: spec,
      topics: topics,
    );
    if (paper == null) {
      showSnack(
        context,
        'No built-in sample questions for these topics yet. Turn on AI in Settings, '
        'or try a topic drill.',
        error: true,
      );
      return;
    }
    await db.savePaper(paper);
    ref.invalidate(subjectPapersProvider(subject.id));
    ref.invalidate(dashboardProvider);
    if (!mounted) return;
    setState(() => _selected.clear());
    await startExamSession(context, ref, paper, ExamMode.practice);
  }

  @override
  Widget build(BuildContext context) {
    final weakAsync = ref.watch(weakAreasProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Weak areas')),
      body: Stack(
        children: [
          weakAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: ErrorBanner('Could not load topic scores: $e'),
              ),
            ),
            data: (rows) {
              if (rows.isEmpty) {
                return ListView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
                  children: const [
                    EmptyState(
                      icon: Icons.insights_outlined,
                      title: 'No topic scores yet',
                      message: 'Finish a paper or a topic drill. Matric Mock then shows '
                          'the topics that need the most work.',
                    ),
                  ],
                );
              }
              return ListView(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 120),
                children: [
                  const Text('Study',
                      style: TextStyle(
                          fontSize: 22, fontWeight: FontWeight.w800, letterSpacing: -0.4)),
                  const SizedBox(height: 4),
                  const Text(
                    'Topics with the lowest score come first. Choose topics and practise them '
                    'in a short paper built only from those topics.',
                    style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary, height: 1.4),
                  ),
                  const SizedBox(height: 14),
                  ...rows.map((row) => _topicCard(row)),
                  const SizedBox(height: 8),
                  Text(
                    ref.watch(settingsProvider).aiReady
                        ? 'AI writes the short practice paper with the same setter, format rules, '
                            'validator and CAPS structure as a normal paper.'
                        : 'AI is off, so the short practice paper uses the topic-tagged built-in '
                            'sample questions with the same format rules and validator.',
                    style: const TextStyle(
                        fontSize: 10.5, color: AppColors.textSecondary, height: 1.4),
                  ),
                ],
              );
            },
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
                            title: _status.isEmpty ? 'AI is writing the practice paper' : _status,
                          )
                        : Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const CircularProgressIndicator(),
                                const SizedBox(height: 12),
                                Text(_status,
                                    style: const TextStyle(color: AppColors.textSecondary)),
                              ],
                            ),
                          ),
                  ),
                ),
              ),
            ),
        ],
      ),
      bottomNavigationBar: weakAsync.maybeWhen(
        data: (rows) => rows.isEmpty
            ? null
            : SafeArea(
                child: Container(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                  decoration: const BoxDecoration(
                    color: AppColors.surface,
                    border: Border(top: BorderSide(color: AppColors.stroke)),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          _selected.isEmpty
                              ? 'Choose topics to practise'
                              : '${_selected.length} topic${_selected.length == 1 ? '' : 's'} chosen',
                          style: const TextStyle(
                              fontSize: 12, color: AppColors.textSecondary),
                        ),
                      ),
                      FilledButton.icon(
                        onPressed: _busy || _selected.isEmpty
                            ? null
                            : () => _practise(rows),
                        icon: const Icon(Icons.fitness_center, size: 17),
                        label: const Text('Practise these'),
                      ),
                    ],
                  ),
                ),
              ),
        orElse: () => null,
      ),
    );
  }

  Widget _topicCard(TopicPerformance row) {
    final subject = CapsData.subject(row.subjectId);
    final accent = accentFor(row.subjectId);
    final selected = _selected.contains(_key(row));
    final pct = row.percentage;
    final color = pct < 50
        ? AppColors.danger
        : pct < 70
            ? AppColors.warning
            : AppColors.success;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: AppCard(
        accent: selected ? accent : null,
        padding: const EdgeInsets.all(12),
        onTap: () => setState(() {
          if (selected) {
            _selected.remove(_key(row));
          } else {
            _selected.add(_key(row));
          }
        }),
        child: Row(
          children: [
            Icon(
              selected ? Icons.check_circle : Icons.radio_button_unchecked,
              size: 20,
              color: selected ? accent : AppColors.textSecondary,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Pill(subject?.shortName ?? row.subjectId, color: accent),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(row.topic,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontSize: 13, fontWeight: FontWeight.w700)),
                      ),
                      const SizedBox(width: 8),
                      Text('${pct.round()}%',
                          style: TextStyle(
                              fontSize: 14, fontWeight: FontWeight.w800, color: color)),
                    ],
                  ),
                  const SizedBox(height: 7),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: LinearProgressIndicator(
                      value: (pct / 100).clamp(0.0, 1.0),
                      minHeight: 6,
                      backgroundColor: AppColors.stroke,
                      color: color,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    '${row.attempts} attempt${row.attempts == 1 ? '' : 's'} - '
                    '${row.awarded.toStringAsFixed(1)} of ${row.total} marks',
                    style: const TextStyle(fontSize: 10.5, color: AppColors.textSecondary),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
