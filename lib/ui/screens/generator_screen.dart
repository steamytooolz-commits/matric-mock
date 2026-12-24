import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../ai/ai_client.dart';
import '../../ai/thinking.dart';
import '../../core/theme.dart';
import '../../core/utils.dart';
import '../../data/caps_data.dart';
import '../../state/providers.dart';
import '../widgets/common.dart';
import '../widgets/thinking_panel.dart';
import 'thinking_review_screen.dart';

class GeneratorScreen extends ConsumerStatefulWidget {
  const GeneratorScreen({
    super.key,
    required this.subjectId,
    required this.paperNumber,
  });

  final String subjectId;
  final int paperNumber;

  @override
  ConsumerState<GeneratorScreen> createState() => _GeneratorScreenState();
}

class _GeneratorScreenState extends ConsumerState<GeneratorScreen> {
  final _yearController = TextEditingController(text: '${DateTime.now().year}');
  final _topicController = TextEditingController();
  String _difficulty = 'Standard';
  String _session = 'November';
  bool _busy = false;
  String _status = '';
  String? _error;
  String? _lastLogId;
  ThinkingTracker? _tracker;

  @override
  void dispose() {
    _yearController.dispose();
    _topicController.dispose();
    super.dispose();
  }

  Future<void> _generate() async {
    if (_busy) return;
    final settings = ref.read(settingsProvider);
    if (!settings.aiReady) {
      setState(() {
        _error = 'Add an AI endpoint in Settings first (base URL, setter model and '
            'enable AI). Keyless endpoints such as https://g4f.space/v1 work too.';
      });
      return;
    }
    final subject = CapsData.subjectOrThrow(widget.subjectId);
    final spec = subject.paper(widget.paperNumber);
    if (spec == null) return;
    final year = int.tryParse(_yearController.text.trim()) ?? DateTime.now().year;

    final tracker = ThinkingTracker(
      kind: 'generate',
      subjectId: subject.id,
      subjectName: subject.name,
      paperNumber: spec.number,
      paperTitle: '${subject.name} ${spec.label}',
      model: settings.setterModel,
      reviewerModel: settings.autoReview ? settings.reviewerModel : '',
      budgetMinutes: settings.aiBudgetMinutes,
      requestTimeoutSeconds: 150,
    );

    setState(() {
      _busy = true;
      _error = null;
      _lastLogId = null;
      _status = 'Starting...';
      _tracker = tracker;
    });

    final db = ref.read(databaseProvider);
    try {
      final outcome = await ref.read(examSetterProvider).generate(
            subject: subject,
            spec: spec,
            difficulty: _difficulty,
            year: year,
            session: _session,
            focusTopic: _topicController.text.trim().isEmpty
                ? null
                : _topicController.text.trim(),
            tracker: tracker,
            finishRun: false,
            onStatus: (status) {
              if (mounted) setState(() => _status = status);
            },
          );

      var paper = outcome.paper;
      await db.savePaper(paper);
      ref.invalidate(subjectPapersProvider(subject.id));
      ref.invalidate(dashboardProvider);

      if (settings.autoReview && !tracker.expired) {
        if (mounted) setState(() => _status = 'Moderating the paper...');
        final report = await ref.read(reviewerProvider).review(paper, spec, tracker: tracker);
        paper = paper.copyWith(
          status: report.approved ? 'approved' : 'needs_review',
          moderation: report,
        );
        await db.savePaper(paper);
        ref.invalidate(subjectPapersProvider(subject.id));
        tracker.approved = report.approved;
        tracker.moderationScore = report.score;
      }

      tracker.finish(
        status: outcome.complete
            ? GenerationStatus.complete
            : (tracker.expired ? GenerationStatus.stopped : GenerationStatus.partial),
        summary: outcome.complete
            ? 'Paper generated${settings.autoReview ? ' and moderated' : ''}.'
            : 'The paper is not complete. What arrived was saved.',
        partialNote: outcome.complete ? '' : outcome.note,
        paperId: paper.id,
      );
      await db.saveLog(tracker.toLog());
      ref.invalidate(recentLogsProvider);
      ref.invalidate(paperLogsProvider(paper.id));

      if (!mounted) return;
      setState(() {
        _busy = false;
        _tracker = null;
        _lastLogId = tracker.id;
      });
      if (outcome.complete) showConfetti(context);
      await Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => ThinkingReviewScreen(logId: tracker.id)),
      );
    } on AiException catch (e) {
      tracker.finish(
        status: GenerationStatus.failed,
        summary: 'The run did not finish.',
        error: e.message,
      );
      await db.saveLog(tracker.toLog());
      ref.invalidate(recentLogsProvider);
      if (mounted) {
        setState(() {
          _error = e.message;
          _lastLogId = tracker.id;
        });
      }
    } catch (e) {
      tracker.finish(
        status: GenerationStatus.failed,
        summary: 'The run did not finish.',
        error: '$e',
      );
      await db.saveLog(tracker.toLog());
      ref.invalidate(recentLogsProvider);
      if (mounted) {
        setState(() {
          _error = 'Generation failed: $e';
          _lastLogId = tracker.id;
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _tracker = null;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final subject = CapsData.subjectOrThrow(widget.subjectId);
    final spec = subject.paper(widget.paperNumber)!;
    final accent = accentFor(widget.subjectId);
    final settings = ref.watch(settingsProvider);

    return Scaffold(
      appBar: AppBar(title: Text('New ${subject.shortName} ${spec.label}')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 30),
        children: [
          AppCard(
            accent: accent,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(spec.title,
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text(
                    '${spec.totalMarks} marks - ${AppUtils.formatDuration(spec.durationMinutes)}',
                    style: const TextStyle(
                        fontSize: 11.5, color: AppColors.textSecondary)),
                const SizedBox(height: 10),
                Text(
                  'The Exam Setter writes a full paper with a marking guideline in the '
                  'official structure. Marks and totals are checked before it is saved. '
                  'You can watch each stage and the live text while it works.',
                  style: TextStyle(
                      fontSize: 11.5,
                      color: AppColors.textSecondary.withValues(alpha: 0.95),
                      height: 1.4),
                ),
              ],
            ),
          ),
          if (!settings.aiReady) ...[
            const SizedBox(height: 12),
            AppCard(
              accent: AppColors.warning,
              child: Row(
                children: [
                  const Icon(Icons.key_off_outlined, size: 20, color: AppColors.warning),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'AI is not enabled. Open Settings, add a base URL and model, then '
                      'turn on AI. No key is needed for keyless endpoints.',
                      style: const TextStyle(fontSize: 11.5, height: 1.4),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 16),
          SectionHeader('Settings for this paper'),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Difficulty',
                    style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  children: CapsData.difficultyOptions.map((d) {
                    final selected = _difficulty == d;
                    return ChoiceChip(
                      label: Text(d),
                      selected: selected,
                      selectedColor: accent.withValues(alpha: 0.2),
                      labelStyle: TextStyle(
                        fontSize: 12,
                        color: selected ? accent : AppColors.textSecondary,
                        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                      ),
                      onSelected: _busy ? null : (_) => setState(() => _difficulty = d),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _yearController,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Year',
                          labelStyle: TextStyle(fontSize: 12),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: _session,
                        decoration: const InputDecoration(
                          labelText: 'Session',
                          labelStyle: TextStyle(fontSize: 12),
                        ),
                        items: const [
                          DropdownMenuItem(value: 'November', child: Text('November')),
                          DropdownMenuItem(value: 'May/June', child: Text('May/June')),
                          DropdownMenuItem(value: 'Trial', child: Text('Trial')),
                        ],
                        onChanged: _busy ? null : (v) => setState(() => _session = v ?? 'November'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _topicController,
                  decoration: const InputDecoration(
                    labelText: 'Focus topic (optional)',
                    hintText: 'e.g. foreign exchange, poetry, data handling',
                    labelStyle: TextStyle(fontSize: 12),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Time budget: ${settings.aiBudgetMinutes} min for the setter and reviewer '
                  'together. Auto-review is ${settings.autoReview ? 'on' : 'off'}. '
                  'Change both in Settings.',
                  style: const TextStyle(fontSize: 10.5, color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
          if (_tracker != null) ...[
            const SizedBox(height: 14),
            ThinkingPanel(
              tracker: _tracker!,
              accent: accent,
              title: _status.isEmpty ? 'AI is working' : _status,
            ),
          ],
          if (_error != null) ...[
            const SizedBox(height: 12),
            ErrorBanner(_error!, onDismiss: () => setState(() => _error = null)),
            if (_lastLogId != null) ...[
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => ThinkingReviewScreen(logId: _lastLogId!),
                  ),
                ),
                icon: const Icon(Icons.history, size: 17),
                label: const Text('Open the run record'),
              ),
            ],
          ],
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: _busy ? null : _generate,
            style: FilledButton.styleFrom(
              backgroundColor: accent,
              foregroundColor: AppColors.background,
            ),
            icon: _busy
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.auto_awesome, size: 18),
            label: Text(_busy ? 'Working...' : 'Generate full paper'),
          ),
          if (_busy) ...[
            const SizedBox(height: 10),
            const Text(
              'Keep the app open. The run stops on its own when the time budget ends, '
              'and keeps whatever arrived.',
              style: TextStyle(fontSize: 10.5, color: AppColors.textSecondary),
            ),
          ],
        ],
      ),
    );
  }
}
