import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../ai/ai_client.dart';
import '../../core/theme.dart';
import '../../core/utils.dart';
import '../../data/caps_data.dart';
import '../../data/models.dart';
import '../../state/providers.dart';
import '../widgets/common.dart';
import 'paper_detail_screen.dart';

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
  Paper? _generated;

  @override
  void dispose() {
    _yearController.dispose();
    _topicController.dispose();
    super.dispose();
  }

  Future<void> _generate() async {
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

    setState(() {
      _busy = true;
      _error = null;
      _generated = null;
      _status = 'Starting...';
    });

    try {
      var paper = await ref.read(examSetterProvider).generate(
            subject: subject,
            spec: spec,
            difficulty: _difficulty,
            year: year,
            session: _session,
            focusTopic: _topicController.text.trim().isEmpty
                ? null
                : _topicController.text.trim(),
            onStatus: (status) {
              if (mounted) setState(() => _status = status);
            },
          );

      await ref.read(databaseProvider).savePaper(paper);
      ref.invalidate(subjectPapersProvider(subject.id));
      ref.invalidate(dashboardProvider);

      if (settings.autoReview) {
        if (mounted) setState(() => _status = 'Moderating the paper...');
        final report = await ref.read(reviewerProvider).review(paper, spec);
        paper = paper.copyWith(
          status: report.approved ? 'approved' : 'needs_review',
          moderation: report,
        );
        await ref.read(databaseProvider).savePaper(paper);
        ref.invalidate(subjectPapersProvider(subject.id));
      }

      if (mounted) {
        setState(() {
          _generated = paper;
          _status = paper.isApproved
              ? 'Paper generated and approved.'
              : 'Paper generated. Review the moderation notes.';
        });
        showConfetti(context);
      }
    } on AiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (e) {
      if (mounted) setState(() => _error = 'Generation failed: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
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
                  'official structure. Marks and totals are checked before it is saved.',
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
                  'Reviews save automatically. Auto-review is '
                  '${settings.autoReview ? 'on' : 'off'} in Settings.',
                  style: const TextStyle(fontSize: 10.5, color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            ErrorBanner(_error!, onDismiss: () => setState(() => _error = null)),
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
            const SizedBox(height: 12),
            Row(
              children: [
                const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(strokeWidth: 2)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(_status,
                      style: const TextStyle(
                          fontSize: 11.5, color: AppColors.textSecondary)),
                ),
              ],
            ),
          ],
          if (_generated != null && !_busy) ...[
            const SizedBox(height: 14),
            AppCard(
              accent: AppColors.success,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.check_circle_outline,
                          color: AppColors.success, size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(_status,
                            style: const TextStyle(
                                fontSize: 12.5, fontWeight: FontWeight.w600)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: () => Navigator.of(context).pushReplacement(
                        MaterialPageRoute(
                          builder: (_) => PaperDetailScreen(paperId: _generated!.id),
                        ),
                      ),
                      child: const Text('Open the paper'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
