import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../ai/ai_client.dart';
import '../../core/theme.dart';
import '../../core/utils.dart';
import '../../data/caps_data.dart';
import '../../data/coach_models.dart';
import '../../data/models.dart';
import '../../data/settings.dart';
import '../../services/spaced_repetition.dart';
import '../../services/topic_practice_builder.dart';
import '../../state/providers.dart';
import '../helpers.dart';
import '../widgets/common.dart';

/// Wrong-answer revision bank with spaced repetition. Cards due today show as
/// a flashcard: write an answer, AI marks it (or the memo shows with AI off),
/// then the card is scheduled again on the 1, 3, 7, 14 day steps.
class RevisionScreen extends ConsumerStatefulWidget {
  const RevisionScreen({super.key});

  @override
  ConsumerState<RevisionScreen> createState() => _RevisionScreenState();
}

class _RevisionScreenState extends ConsumerState<RevisionScreen> {
  final _answerController = TextEditingController();
  List<RevisionCard> _due = [];
  List<RevisionCard> _all = [];
  bool _loading = true;
  bool _busy = false;
  RevisionCard? _active;
  bool _memoShown = false;
  bool _aiMarked = false;
  double? _awarded;
  String _feedback = '';
  bool _scheduled = false;
  bool _scheduledCorrect = false;
  int? _scheduledDays;
  int? _scheduledNextMs;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  @override
  void dispose() {
    _answerController.dispose();
    super.dispose();
  }

  void _resetCardState() {
    _answerController.clear();
    _memoShown = false;
    _aiMarked = false;
    _awarded = null;
    _feedback = '';
    _scheduled = false;
    _scheduledCorrect = false;
    _scheduledDays = null;
    _scheduledNextMs = null;
  }

  Future<void> _reload({bool keepActive = false}) async {
    final db = ref.read(databaseProvider);
    final due = await db.dueRevisionCards();
    final all = await db.revisionCards();
    if (!mounted) return;
    setState(() {
      _due = due;
      _all = all;
      _loading = false;
      if (!keepActive) {
        if (_active == null || !due.any((c) => c.id == _active!.id)) {
          _active = due.isEmpty ? null : due.first;
          _resetCardState();
        }
      }
    });
  }

  void _nextCard() {
    setState(() {
      _active = _due.isEmpty ? null : _due.first;
      _resetCardState();
    });
  }

  Future<void> _aiCheck(RevisionCard card) async {
    final text = _answerController.text.trim();
    if (text.isEmpty) {
      showSnack(context, 'Write your answer first.');
      return;
    }
    setState(() => _busy = true);
    try {
      final subject = CapsData.subjectOrThrow(card.subjectId);
      final q = QuestionItem(
        id: 'rev-${card.id}',
        number: '1',
        prompt: card.questionText,
        marks: card.marks,
        type: QuestionType.shortAnswer,
        memo: MemoItem(
          answer: card.modelAnswer,
          rubric: const ['Model answer from the revision bank'],
          cognitiveLevel: 'Application',
          topic: card.topic,
        ),
      );
      final paper = Paper(
        id: 'revision-${card.id}',
        subjectId: card.subjectId,
        paperNumber: TopicPracticeBuilder.paperNumberForTopic(subject, card.topic),
        title: 'Revision: ${card.topic}',
        year: DateTime.now().year,
        session: 'Revision',
        difficulty: 'Revision',
        durationMinutes: 0,
        totalMarks: card.marks,
        sections: [
          PaperSection(
            id: 'revision-section',
            title: 'Revision card',
            instructions: '',
            questions: [q],
          ),
        ],
      );
      final outcomes = await ref.read(markerProvider).aiMark(
            paper,
            {q.id: AnswerRecord(text: text)},
          );
      final outcome = outcomes[q.id];
      if (outcome == null) {
        throw AiException('The AI marker did not return a mark.');
      }
      final correct = SpacedRepetition.isCorrect(outcome.marks, card.marks);
      if (!mounted) return;
      setState(() {
        _awarded = outcome.marks;
        _feedback = outcome.feedback;
        _aiMarked = true;
        _memoShown = true;
        _busy = false;
      });
      await _schedule(card, correct: correct);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _memoShown = true;
      });
      showSnack(context, 'AI marking failed: $e. Compare with the memo and rate yourself.',
          error: true);
    }
  }

  Future<void> _schedule(RevisionCard card, {required bool correct}) async {
    final now = DateTime.now();
    final db = ref.read(databaseProvider);
    final updated = card.copyWith(
      intervalDays: SpacedRepetition.nextIntervalDays(
        currentIntervalDays: card.intervalDays,
        correct: correct,
      ),
      nextReviewAtMs: SpacedRepetition.nextReviewAtMs(
        now,
        currentIntervalDays: card.intervalDays,
        correct: correct,
      ),
      reviews: card.reviews + 1,
      correctCount: card.correctCount + (correct ? 1 : 0),
      lastReviewedAtMs: now.millisecondsSinceEpoch,
    );
    await db.saveRevisionCard(updated);
    await db.logActivity(kind: 'revision', subjectId: card.subjectId);
    if (!mounted) return;
    setState(() {
      _active = updated;
      _scheduled = true;
      _scheduledCorrect = correct;
      _scheduledDays = updated.intervalDays;
      _scheduledNextMs = updated.nextReviewAtMs;
    });
    ref.invalidate(revisionBankProvider);
    ref.invalidate(dueRevisionCardsProvider);
    ref.invalidate(dashboardProvider);
    ref.invalidate(progressDashboardProvider);
    await _reload(keepActive: true);
  }

  Future<void> _deleteCard(RevisionCard card) async {
    final ok = await confirm(
      context,
      title: 'Remove this card?',
      message: 'It will be deleted from the revision bank on this device.',
      confirmLabel: 'Remove',
      destructive: true,
    );
    if (!ok) return;
    await ref.read(databaseProvider).deleteRevisionCard(card.id);
    ref.invalidate(revisionBankProvider);
    ref.invalidate(dueRevisionCardsProvider);
    ref.invalidate(dashboardProvider);
    if (mounted) showSnack(context, 'Card removed.');
    await _reload();
  }

  Future<void> _addCard() async {
    final db = ref.read(databaseProvider);
    String subjectId = CapsData.subjects.first.id;
    final topicCtrl = TextEditingController();
    final questionCtrl = TextEditingController();
    final answerCtrl = TextEditingController();
    int marks = 3;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheet) => Padding(
          padding: EdgeInsets.fromLTRB(
              16, 12, 16, MediaQuery.of(sheetContext).viewInsets.bottom + 20),
          child: SingleChildScrollView(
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
                const Text('Add a revision card',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: subjectId,
                  decoration: const InputDecoration(labelText: 'Subject'),
                  items: CapsData.subjects
                      .map((s) => DropdownMenuItem(value: s.id, child: Text(s.name)))
                      .toList(),
                  onChanged: (v) => setSheet(() => subjectId = v ?? subjectId),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: topicCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Topic (optional)',
                    hintText: 'e.g. Financial maths',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: questionCtrl,
                  minLines: 2,
                  maxLines: 4,
                  decoration: const InputDecoration(labelText: 'Question'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: answerCtrl,
                  minLines: 2,
                  maxLines: 5,
                  decoration: const InputDecoration(labelText: 'Model answer / memo'),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Text('Marks: $marks', style: const TextStyle(fontSize: 12)),
                    Expanded(
                      child: Slider(
                        value: marks.toDouble(),
                        min: 1,
                        max: 10,
                        divisions: 9,
                        label: '$marks',
                        onChanged: (v) => setSheet(() => marks = v.round()),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: () async {
                      if (questionCtrl.text.trim().isEmpty ||
                          answerCtrl.text.trim().isEmpty) {
                        showSnack(
                          sheetContext,
                          'Add a question and a model answer.',
                          error: true,
                        );
                        return;
                      }
                      final now = DateTime.now();
                      final card = RevisionCard(
                        id: AppUtils.newId('rev'),
                        subjectId: subjectId,
                        topic: topicCtrl.text.trim().isEmpty ? 'General' : topicCtrl.text.trim(),
                        questionText: questionCtrl.text.trim(),
                        modelAnswer: answerCtrl.text.trim(),
                        marks: marks,
                        createdAtMs: now.millisecondsSinceEpoch,
                        nextReviewAtMs: now.millisecondsSinceEpoch,
                        intervalDays: 0,
                      );
                      await db.saveRevisionCard(card);
                      if (sheetContext.mounted) Navigator.of(sheetContext).pop();
                      ref.invalidate(revisionBankProvider);
                      ref.invalidate(dueRevisionCardsProvider);
                      ref.invalidate(dashboardProvider);
                      await _reload();
                      if (mounted) showSnack(context, 'Card added to the revision bank.');
                    },
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('Save card'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    topicCtrl.dispose();
    questionCtrl.dispose();
    answerCtrl.dispose();
  }

  Future<void> _export(String kind) async {
    if (_busy) return;
    if (_all.isEmpty) {
      showSnack(context, 'The revision bank is empty.');
      return;
    }
    final pdf = ref.read(pdfServiceProvider);
    setState(() => _busy = true);
    try {
      final File file = kind == 'pdf'
          ? await pdf.revisionBankPdf(_all)
          : await pdf.revisionBankCsv(_all);
      if (mounted) showSnack(context, 'Saved to ${file.path}');
      await pdf.share(
        file,
        subject: 'Matric Mock revision bank',
        mimeType: kind == 'pdf' ? 'application/pdf' : 'text/csv',
      );
    } catch (e) {
      if (mounted) showSnack(context, 'Export failed: $e', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Revision'),
          actions: [
            PopupMenuButton<String>(
              tooltip: 'Export revision bank',
              onSelected: _export,
              itemBuilder: (context) => const [
                PopupMenuItem(value: 'pdf', child: Text('Revision bank PDF')),
                PopupMenuItem(value: 'csv', child: Text('Revision bank CSV')),
              ],
            ),
          ],
          bottom: TabBar(
            tabs: [
              Tab(text: 'Due today (${_due.length})'),
              Tab(text: 'All cards (${_all.length})'),
            ],
          ),
        ),
        body: Stack(
          children: [
            TabBarView(
              children: [
                _dueTab(settings),
                _allTab(),
              ],
            ),
            if (_busy)
              Positioned.fill(
                child: Container(
                  color: AppColors.background.withValues(alpha: 0.9),
                  child: const Center(child: CircularProgressIndicator()),
                ),
              ),
          ],
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: _busy ? null : _addCard,
          icon: const Icon(Icons.add),
          label: const Text('Add card'),
        ),
      ),
    );
  }

  Widget _dueTab(AppSettings settings) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    final card = _active;
    if (card == null) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
        children: [
          EmptyState(
            icon: Icons.event_available_outlined,
            title: 'Nothing due today',
            message: _all.isEmpty
                ? 'Wrong answers from marked papers will appear here with review dates. '
                    'You can also add a card by hand.'
                : 'You have ${_all.length} card${_all.length == 1 ? '' : 's'} in the bank. '
                    'The next review is scheduled for later. Come back tomorrow.',
            action: OutlinedButton.icon(
              onPressed: _addCard,
              icon: const Icon(Icons.add, size: 17),
              label: const Text('Add a card'),
            ),
          ),
        ],
      );
    }
    final subject = CapsData.subject(card.subjectId);
    final accent = accentFor(card.subjectId);
    final aiReady = settings.aiReady;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 110),
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            Pill(subject?.shortName ?? card.subjectId, color: accent),
            Pill(card.topic, color: AppColors.consumer),
            Pill('${card.marks} marks', color: AppColors.textSecondary),
            if (card.reviews > 0)
              Pill('review ${card.reviews + 1}', color: AppColors.textSecondary),
          ],
        ),
        const SizedBox(height: 10),
        AppCard(
          accent: accent,
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('QUESTION',
                  style: TextStyle(
                      fontSize: 9.5,
                      letterSpacing: 0.8,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textSecondary)),
              const SizedBox(height: 6),
              Text(card.questionText,
                  style: const TextStyle(fontSize: 15.5, height: 1.5, fontWeight: FontWeight.w600)),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (!_memoShown) ...[
          TextField(
            controller: _answerController,
            enabled: !_busy,
            minLines: 4,
            maxLines: null,
            decoration: const InputDecoration(
              hintText: 'Write your answer from memory...',
            ),
          ),
          const SizedBox(height: 12),
          if (aiReady) ...[
            FilledButton.icon(
              onPressed: _busy ? null : () => _aiCheck(card),
              style: FilledButton.styleFrom(
                backgroundColor: accent,
                foregroundColor: AppColors.background,
              ),
              icon: _busy
                  ? const SizedBox(
                      width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.smart_toy_outlined, size: 18),
              label: Text(_busy ? 'AI is marking...' : 'Check with AI'),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _busy ? null : () => setState(() => _memoShown = true),
              icon: const Icon(Icons.visibility_outlined, size: 17),
              label: const Text('Show memo instead'),
            ),
          ] else
            FilledButton.icon(
              onPressed: _busy
                  ? null
                  : () {
                      if (_answerController.text.trim().isEmpty) {
                        showSnack(context, 'Write your answer first.');
                        return;
                      }
                      setState(() => _memoShown = true);
                    },
              style: FilledButton.styleFrom(
                backgroundColor: accent,
                foregroundColor: AppColors.background,
              ),
              icon: const Icon(Icons.menu_book_outlined, size: 18),
              label: const Text('Show memo'),
            ),
        ] else ...[
          if (_answerController.text.trim().isNotEmpty) ...[
            AppCard(
              padding: const EdgeInsets.all(13),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('YOUR ANSWER',
                      style: TextStyle(
                          fontSize: 9,
                          letterSpacing: 0.6,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textSecondary)),
                  const SizedBox(height: 4),
                  Text(_answerController.text.trim(),
                      style: const TextStyle(fontSize: 12.5, height: 1.45)),
                ],
              ),
            ),
            const SizedBox(height: 10),
          ],
          if (_aiMarked && _awarded != null) ...[
            AppCard(
              accent: _scheduledCorrect ? AppColors.success : AppColors.warning,
              padding: const EdgeInsets.all(13),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${_awarded!.toStringAsFixed(_awarded! % 1 == 0 ? 0 : 1)} / ${card.marks} marks',
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                  ),
                  if (_feedback.trim().isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(_feedback,
                        style: const TextStyle(
                            fontSize: 11.5, color: AppColors.textSecondary, height: 1.4)),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 10),
          ],
          AppCard(
            padding: const EdgeInsets.all(13),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('MEMO',
                    style: TextStyle(
                        fontSize: 9,
                        letterSpacing: 0.6,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textSecondary)),
                const SizedBox(height: 4),
                Text(card.modelAnswer, style: const TextStyle(fontSize: 12.5, height: 1.45)),
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (_scheduled) ...[
            AppCard(
              accent: _scheduledCorrect ? AppColors.success : AppColors.warning,
              padding: const EdgeInsets.all(13),
              child: Row(
                children: [
                  Icon(_scheduledCorrect ? Icons.check_circle : Icons.refresh,
                      color: _scheduledCorrect ? AppColors.success : AppColors.warning,
                      size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _scheduledCorrect
                          ? 'Correct. Next review in ${_scheduledDays ?? 1} '
                              'day${(_scheduledDays ?? 1) == 1 ? '' : 's'} '
                              '(${_scheduledNextMs == null ? '' : AppUtils.formatDate(DateTime.fromMillisecondsSinceEpoch(_scheduledNextMs!))}).'
                          : 'Not yet. Back to 1 day and it will come up again tomorrow.',
                      style: const TextStyle(fontSize: 11.5, height: 1.4),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _nextCard,
              icon: const Icon(Icons.arrow_forward, size: 18),
              label: Text(_due.isEmpty ? 'Done for today' : 'Next due card'),
            ),
          ] else ...[
            const Text('How did you do?',
                style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _busy ? null : () => _schedule(card, correct: true),
                    style: FilledButton.styleFrom(backgroundColor: AppColors.success),
                    icon: const Icon(Icons.check, size: 18),
                    label: const Text('I got it right'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _busy ? null : () => _schedule(card, correct: false),
                    icon: const Icon(Icons.close, size: 18),
                    label: const Text('I was wrong'),
                  ),
                ),
              ],
            ),
          ],
        ],
      ],
    );
  }

  Widget _allTab() {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_all.isEmpty) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
        children: const [
          EmptyState(
            icon: Icons.style_outlined,
            title: 'Revision bank is empty',
            message: 'Wrong or partly wrong answers from marked papers are added here. '
                'You can also add a card by hand.',
          ),
        ],
      );
    }
    final now = DateTime.now();
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 110),
      children: _all.map((card) {
        final subject = CapsData.subject(card.subjectId);
        final accent = accentFor(card.subjectId);
        final days = SpacedRepetition.daysUntilReview(card, now);
        final dueText = days <= 0
            ? 'Due today'
            : 'Due in $days day${days == 1 ? '' : 's'} (${AppUtils.formatDate(DateTime.fromMillisecondsSinceEpoch(card.nextReviewAtMs))})';
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: AppCard(
            padding: EdgeInsets.zero,
            child: Theme(
              data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                tilePadding: const EdgeInsets.symmetric(horizontal: 14),
                childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                leading: Icon(Icons.menu_book_outlined, size: 19, color: accent),
                title: Text(card.questionText,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12, height: 1.35)),
                subtitle: Padding(
                  padding: const EdgeInsets.only(top: 5),
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Pill(subject?.shortName ?? card.subjectId, color: accent),
                      Pill(card.topic, color: AppColors.consumer),
                      Text(dueText,
                          style: const TextStyle(
                              fontSize: 10, color: AppColors.textSecondary)),
                    ],
                  ),
                ),
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('MODEL ANSWER',
                            style: TextStyle(
                                fontSize: 9,
                                letterSpacing: 0.6,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textSecondary)),
                        const SizedBox(height: 3),
                        Text(card.modelAnswer,
                            style: const TextStyle(fontSize: 12, height: 1.45)),
                        const SizedBox(height: 8),
                        Text(
                          '${card.marks} marks - interval ${card.intervalDays} '
                          'day${card.intervalDays == 1 ? '' : 's'} - '
                          '${card.reviews} review${card.reviews == 1 ? '' : 's'}, '
                          '${card.correctCount} correct',
                          style: const TextStyle(
                              fontSize: 10.5, color: AppColors.textSecondary),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            OutlinedButton.icon(
                              onPressed: () => _deleteCard(card),
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(0, 36),
                                textStyle: const TextStyle(fontSize: 11.5),
                                foregroundColor: AppColors.danger,
                              ),
                              icon: const Icon(Icons.delete_outline, size: 15),
                              label: const Text('Remove'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}
