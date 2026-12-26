import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../ai/marker.dart';
import '../../core/theme.dart';
import '../../core/utils.dart';
import '../../data/caps_data.dart';
import '../../data/models.dart';
import '../../services/revision_bank.dart';
import '../../services/topic_scoring.dart';
import '../../state/providers.dart';
import '../widgets/common.dart';

class PracticeSessionScreen extends ConsumerStatefulWidget {
  const PracticeSessionScreen({
    super.key,
    required this.subjectId,
    this.initialTopic,
  });

  final String subjectId;
  final String? initialTopic;

  @override
  ConsumerState<PracticeSessionScreen> createState() => _PracticeSessionScreenState();
}

class _PracticeSessionScreenState extends ConsumerState<PracticeSessionScreen> {
  final _textController = TextEditingController();
  List<QuestionItem> _all = [];
  List<QuestionItem> _questions = [];
  String? _topic;
  int _index = 0;
  int? _selectedOption;
  MarkOutcome? _outcome;
  final Map<String, MarkOutcome> _results = {};
  final Map<String, String> _answers = {};
  bool _built = false;
  bool _finished = false;
  DateTime _started = DateTime.now();

  @override
  void initState() {
    super.initState();
    _topic = widget.initialTopic;
  }

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  void _build(List<Paper> papers) {
    final seen = <String>{};
    final pool = <QuestionItem>[];
    for (final paper in papers) {
      for (final q in paper.allQuestions) {
        final key = '${q.prompt.trim().toLowerCase()}|${q.marks}';
        if (seen.add(key)) pool.add(q);
      }
    }
    _all = pool;
    _applyFilter(shuffle: true);
    _built = true;
  }

  void _applyFilter({bool shuffle = false}) {
    var filtered = _topic == null
        ? List<QuestionItem>.from(_all)
        : _all.where((q) => q.memo.topic == _topic).toList();
    if (filtered.isEmpty) filtered = List<QuestionItem>.from(_all);
    if (shuffle) filtered.shuffle(Random());
    _questions = filtered.take(10).toList();
    _index = 0;
    _selectedOption = null;
    _outcome = null;
    _textController.clear();
    _finished = false;
    _results.clear();
    _answers.clear();
    _started = DateTime.now();
  }

  Future<void> _saveSession() async {
    if (_results.isEmpty) return;
    final now = DateTime.now();
    var total = 0.0;
    var awarded = 0.0;
    final answers = <String, AnswerRecord>{};
    for (final q in _questions) {
      total += q.marks;
      final outcome = _results[q.id];
      if (outcome != null) awarded += outcome.marks;
      answers[q.id] = AnswerRecord(
        text: _answers[q.id] ?? '',
        selectedIndex: null,
        awardedMarks: outcome?.marks,
        feedback: outcome?.feedback ?? '',
      );
    }
    final attempt = ExamAttempt(
      id: 'practice-${now.millisecondsSinceEpoch}',
      paperId: 'practice',
      subjectId: widget.subjectId,
      paperTitle: _topic == null ? 'Topic drill' : 'Topic drill: $_topic',
      paperNumber: 0,
      mode: ExamMode.practice,
      startedAtMs: _started.millisecondsSinceEpoch,
      durationMinutes: 0,
      totalMarks: total.round(),
      answers: answers,
      submitted: true,
      submittedAtMs: now.millisecondsSinceEpoch,
      score: awarded,
      timeUsedSeconds: now.difference(_started).inSeconds,
    );
    final db = ref.read(databaseProvider);
    await db.saveAttempt(attempt);
    final topicResults = TopicScoring.resultsForQuestions(
      attemptId: attempt.id,
      subjectId: widget.subjectId,
      questions: _questions,
      answers: answers,
      createdAtMs: now.millisecondsSinceEpoch,
    );
    await db.saveTopicResults(attempt.id, topicResults);
    await RevisionBank.syncAfterMarking(
      db: db,
      attemptId: attempt.id,
      subjectId: widget.subjectId,
      questions: _questions,
      answers: answers,
    );
    await db.logActivity(
      kind: 'practice',
      subjectId: widget.subjectId,
      attemptId: attempt.id,
      timestampMs: now.millisecondsSinceEpoch,
    );
    ref.invalidate(dashboardProvider);
    ref.invalidate(allAttemptsProvider);
    ref.invalidate(submittedAttemptsProvider);
    ref.invalidate(progressDashboardProvider);
    ref.invalidate(topicResultsProvider);
    ref.invalidate(weakAreasProvider);
    ref.invalidate(revisionBankProvider);
    ref.invalidate(dueRevisionCardsProvider);
  }

  void _check() {
    final q = _questions[_index];
    AnswerRecord answer;
    if (q.type == QuestionType.mcq) {
      if (_selectedOption == null) return;
      answer = AnswerRecord(selectedIndex: _selectedOption);
      _answers[q.id] = 'Option ${String.fromCharCode(65 + _selectedOption!)}';
    } else {
      final text = _textController.text;
      if (text.trim().isEmpty) return;
      answer = AnswerRecord(text: text);
      _answers[q.id] = text;
    }
    final outcome = MarkerService.estimate(q, answer);
    setState(() {
      _outcome = outcome;
      _results[q.id] = outcome;
    });
  }

  void _next() {
    if (_index >= _questions.length - 1) {
      setState(() => _finished = true);
      _saveSession();
      if (mounted) showConfetti(context);
      return;
    }
    setState(() {
      _index++;
      _selectedOption = null;
      _outcome = null;
      _textController.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final subject = CapsData.subjectOrThrow(widget.subjectId);
    final accent = accentFor(widget.subjectId);
    final papersAsync = ref.watch(subjectPapersProvider(widget.subjectId));

    return Scaffold(
      appBar: AppBar(
        title: Text('${subject.shortName} drill'),
        actions: [
          if (_questions.isNotEmpty && !_finished)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Center(
                child: Text('${_index + 1}/${_questions.length}',
                    style: const TextStyle(
                        fontSize: 12, color: AppColors.textSecondary)),
              ),
            ),
        ],
      ),
      body: papersAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: ErrorBanner('Could not load questions: $e')),
        data: (papers) {
          if (!_built) _build(papers);
          if (_all.isEmpty) {
            return const EmptyState(
              icon: Icons.quiz_outlined,
              title: 'No questions yet',
              message: 'Build a paper for this subject first, then come back to drill.',
            );
          }
          if (_finished) return _summary(subject, accent);
          return _questionView(subject, accent);
        },
      ),
    );
  }

  Widget _questionView(SubjectSpec subject, Color accent) {
    final q = _questions[_index];
    final checked = _outcome != null;
    final maxMarks = q.marks;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            Pill('Topic: ${_topic ?? 'all'}', color: accent),
            Pill('${_results.length} checked', color: AppColors.textSecondary),
          ],
        ),
        const SizedBox(height: 10),
        AppCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(q.number,
                      style: TextStyle(
                          fontSize: 12, fontWeight: FontWeight.w800, color: accent)),
                  const SizedBox(width: 8),
                  Pill('${q.marks} marks', color: AppColors.textSecondary),
                  const Spacer(),
                  Pill(q.memo.topic, color: AppColors.consumer),
                ],
              ),
              const SizedBox(height: 8),
              Text(q.prompt, style: const TextStyle(fontSize: 14, height: 1.5)),
              if (q.table != null) ...[
                const SizedBox(height: 10),
                _table(q.table!),
              ],
              const SizedBox(height: 12),
              if (q.type == QuestionType.mcq)
                ...List.generate(q.options.length, (i) {
                  final selected = _selectedOption == i;
                  final isCorrect = checked && i == q.correctIndex;
                  final isWrong = checked && selected && i != q.correctIndex;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: checked
                          ? null
                          : () => setState(() => _selectedOption = i),
                      child: Container(
                        padding:
                            const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                        decoration: BoxDecoration(
                          color: isCorrect
                              ? AppColors.success.withValues(alpha: 0.12)
                              : isWrong
                                  ? AppColors.danger.withValues(alpha: 0.12)
                                  : AppColors.surfaceHigh,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: isCorrect
                                ? AppColors.success
                                : isWrong
                                    ? AppColors.danger
                                    : selected
                                        ? accent
                                        : AppColors.stroke,
                          ),
                        ),
                        child: Row(
                          children: [
                            Text(String.fromCharCode(65 + i),
                                style: const TextStyle(
                                    fontSize: 12, fontWeight: FontWeight.w700)),
                            const SizedBox(width: 9),
                            Expanded(
                                child: Text(q.options[i],
                                    style: const TextStyle(fontSize: 12.5))),
                          ],
                        ),
                      ),
                    ),
                  );
                })
              else
                TextField(
                  controller: _textController,
                  enabled: !checked,
                  minLines: q.type == QuestionType.essay ? 6 : 4,
                  maxLines: null,
                  enableInteractiveSelection: false,
                  contextMenuBuilder: (_, _) => const SizedBox.shrink(),
                  decoration: const InputDecoration(
                    hintText: 'Type your answer...',
                    hintStyle: TextStyle(fontSize: 12.5),
                  ),
                ),
            ],
          ),
        ),
        if (!checked) ...[
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _check,
            style: FilledButton.styleFrom(
              backgroundColor: accent,
              foregroundColor: AppColors.background,
            ),
            icon: const Icon(Icons.check, size: 18),
            label: const Text('Check answer'),
          ),
        ] else ...[
          const SizedBox(height: 12),
          AppCard(
            accent: _outcome!.marks >= maxMarks ? AppColors.success : AppColors.warning,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      _outcome!.marks >= maxMarks
                          ? Icons.check_circle_outline
                          : Icons.info_outline,
                      color: _outcome!.marks >= maxMarks
                          ? AppColors.success
                          : AppColors.warning,
                      size: 18,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '${_outcome!.marks.toStringAsFixed(_outcome!.marks % 1 == 0 ? 0 : 1)} / $maxMarks marks',
                      style: const TextStyle(
                          fontSize: 13, fontWeight: FontWeight.w800),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(_outcome!.feedback,
                    style: const TextStyle(
                        fontSize: 11.5, color: AppColors.textSecondary, height: 1.4)),
                const Divider(height: 18),
                const Text('MEMO',
                    style: TextStyle(
                        fontSize: 9,
                        letterSpacing: 0.6,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textSecondary)),
                const SizedBox(height: 3),
                Text(q.memo.answer, style: const TextStyle(fontSize: 12.5, height: 1.45)),
                if (q.memo.rubric.isNotEmpty) ...[
                  const SizedBox(height: 5),
                  ...q.memo.rubric.map((tick) => Padding(
                        padding: const EdgeInsets.only(bottom: 2),
                        child: Text('-  $tick',
                            style: const TextStyle(
                                fontSize: 11,
                                color: AppColors.textSecondary,
                                height: 1.35)),
                      )),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _next,
            icon: Icon(_index >= _questions.length - 1 ? Icons.flag : Icons.arrow_forward,
                size: 18),
            label: Text(_index >= _questions.length - 1 ? 'Finish drill' : 'Next question'),
          ),
        ],
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: DropdownButtonFormField<String>(
                initialValue: _topic,
                decoration: const InputDecoration(
                    labelText: 'Topic filter',
                    labelStyle: TextStyle(fontSize: 12)),
                items: [
                  const DropdownMenuItem<String>(value: null, child: Text('All topics')),
                  ...subject.topics
                      .map((t) => DropdownMenuItem<String>(value: t, child: Text(t))),
                ],
                onChanged: (v) => setState(() {
                  _topic = v;
                  _applyFilter(shuffle: true);
                }),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _summary(SubjectSpec subject, Color accent) {
    var earned = 0.0;
    var total = 0.0;
    for (final q in _questions) {
      total += q.marks;
      earned += _results[q.id]?.marks ?? 0;
    }
    final percentage = total == 0 ? 0.0 : earned / total * 100;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: [
        AppCard(
          child: Column(
            children: [
              ProgressRing(
                value: percentage / 100,
                size: 100,
                strokeWidth: 10,
                color: accent,
                center: Text('${percentage.round()}%',
                    style:
                        const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
              ),
              const SizedBox(height: 12),
              Text('Drill complete',
                  style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 4),
              Text('${earned.toStringAsFixed(0)} / ${total.toStringAsFixed(0)} marks - '
                  'Level ${AppUtils.capsLevel(percentage)} CAPS',
                  style: const TextStyle(
                      fontSize: 12, color: AppColors.textSecondary)),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () => setState(() => _applyFilter(shuffle: true)),
                  child: const Text('Drill again'),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: () => setState(() {
                    _topic = null;
                    _applyFilter(shuffle: true);
                  }),
                  child: const Text('New set'),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        SectionHeader('Answers you can review'),
        ..._questions.map((q) {
          final outcome = _results[q.id];
          return Padding(
            padding: const EdgeInsets.only(bottom: 7),
            child: AppCard(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Expanded(
                    child: Text('${q.number}  ${q.memo.topic}',
                        style: const TextStyle(fontSize: 11.5)),
                  ),
                  Text(
                    outcome == null
                        ? 'not checked'
                        : '${outcome.marks.toStringAsFixed(0)}/${q.marks}',
                    style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: (outcome?.marks ?? 0) >= q.marks
                            ? AppColors.success
                            : AppColors.textSecondary),
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget _table(List<List<String>> rows) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.stroke),
      ),
      child: Table(
        border: const TableBorder(
          horizontalInside: BorderSide(color: AppColors.stroke, width: 0.5),
        ),
        children: rows
            .map((row) => TableRow(
                  children: row
                      .map((cell) => Padding(
                            padding: const EdgeInsets.all(6),
                            child: Text(cell,
                                style: const TextStyle(fontSize: 11, height: 1.3)),
                          ))
                      .toList(),
                ))
            .toList(),
      ),
    );
  }
}
