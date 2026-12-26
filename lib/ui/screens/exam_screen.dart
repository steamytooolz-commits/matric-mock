import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme.dart';
import '../../core/utils.dart';
import '../../data/models.dart';
import '../../services/integrity_engine.dart';
import '../../state/exam_controller.dart';
import '../helpers.dart';
import '../widgets/common.dart';
import 'results_screen.dart';

class ExamScreen extends ConsumerStatefulWidget {
  const ExamScreen({super.key});

  @override
  ConsumerState<ExamScreen> createState() => _ExamScreenState();
}

class _ExamScreenState extends ConsumerState<ExamScreen> with WidgetsBindingObserver {
  int _sectionIndex = 0;
  bool _navigated = false;
  bool _dialogsShown = false;
  int _pointers = 0;
  int _lastWarningSerial = 0;
  Size? _lastSize;
  Orientation? _lastOrientation;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    ref.read(examControllerProvider.notifier).onLifecycleChanged(state);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final size = MediaQuery.sizeOf(context);
    final orientation = MediaQuery.orientationOf(context);
    if (_lastSize != null && _lastSize != size) {
      final ratioChange = (_lastSize!.width / _lastSize!.height) - (size.width / size.height);
      if (ratioChange.abs() > 0.02) {
        ref.read(examControllerProvider.notifier).onDisplayChanged();
      }
    }
    if (_lastOrientation != null && _lastOrientation != orientation) {
      ref.read(examControllerProvider.notifier).onRotated();
    }
    _lastSize = size;
    _lastOrientation = orientation;
  }

  Future<void> _confirmLeave(ExamState exam) async {
    if (exam.phase != ExamPhase.active) {
      Navigator.of(context).pop();
      return;
    }
    final practice = exam.attempt.mode == ExamMode.practice;
    final ok = await confirm(
      context,
      title: practice ? 'Leave practice?' : 'Leave the exam?',
      message: practice
          ? 'Your answers are saved. You can continue later.'
          : 'Your answers are saved and the timer keeps running. You can resume from the '
              'dashboard. Integrity monitoring stays active until you submit.',
      confirmLabel: 'Leave',
      destructive: true,
    );
    if (ok && mounted) {
      ref.read(examControllerProvider.notifier).clearLiveMessage();
      Navigator.of(context).pop();
    }
  }

  Future<void> _confirmSubmit(ExamState exam) async {
    final paper = exam.paper;
    final unanswered = paper.allQuestions
        .where((q) => !(exam.attempt.answers[q.id]?.isAnswered ?? false))
        .length;
    final ok = await confirm(
      context,
      title: 'Submit paper?',
      message: unanswered == 0
          ? 'You answered every question. Submit and see your marks.'
          : '$unanswered question${unanswered == 1 ? ' is' : 's are'} unanswered. '
              'You cannot edit after submitting.',
      confirmLabel: 'Submit',
      destructive: true,
    );
    if (ok) {
      await ref.read(examControllerProvider.notifier).submit();
    }
  }

  void _showWarning(ExamState exam) {
    final message = exam.liveMessage;
    if (message == null || message.isEmpty || exam.warningSerial <= _lastWarningSerial) return;
    _lastWarningSerial = exam.warningSerial;
    HapticFeedback.heavyImpact();
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.surface,
        icon: Icon(
          exam.warningStage >= 2 ? Icons.gpp_maybe : Icons.warning_amber_rounded,
          color: exam.warningStage >= 2 ? AppColors.danger : AppColors.warning,
          size: 34,
        ),
        title: Text(exam.warningStage >= 2 ? 'Final warning' : 'Integrity warning'),
        content: Text(message, style: const TextStyle(height: 1.45)),
        actions: [
          FilledButton(
            onPressed: () {
              Navigator.of(dialogContext).pop();
              ref.read(examControllerProvider.notifier).clearLiveMessage();
            },
            child: Text(exam.warningStage >= 3 ? 'View result' : 'I understand'),
          ),
        ],
      ),
    );
  }

  Future<void> _openPalette(ExamState exam) async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetContext) => _PaletteSheet(
        exam: exam,
        onSelect: (section, index) {
          ref.read(examControllerProvider.notifier).clearLiveMessage();
          Navigator.of(sheetContext).pop();
          setState(() => _sectionIndex = section);
          WidgetsBinding.instance.addPostFrameCallback((_) {
            final key = _questionKeys[exam.paper.sections[section].questions[index].id];
            final ctx = key?.currentContext;
            if (ctx != null) {
              Scrollable.ensureVisible(ctx,
                  duration: const Duration(milliseconds: 300), alignment: 0.1);
            }
          });
        },
      ),
    );
  }

  final Map<String, GlobalKey> _questionKeys = {};

  Future<void> _openMonitor(ExamState exam) async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetContext) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.7,
        maxChildSize: 0.9,
        builder: (context, controller) => ListView(
          controller: controller,
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 26),
          children: [
            Row(
              children: [
                const Text('Live integrity monitor',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                const Spacer(),
                RiskChip(risk: exam.risk),
              ],
            ),
            const SizedBox(height: 6),
            const Text(
              'All detection runs on this phone and works offline. Events are signals, '
              'not proof.',
              style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary, height: 1.4),
            ),
            if (exam.liveNote != null && exam.liveNote!.isNotEmpty) ...[
              const SizedBox(height: 12),
              AppCard(
                accent: AppColors.consumer,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.smart_toy_outlined,
                            size: 16, color: AppColors.consumer),
                        const SizedBox(width: 6),
                        const Text('AI moderator',
                            style: TextStyle(
                                fontSize: 11.5, fontWeight: FontWeight.w700)),
                        if (exam.aiBusy) ...[
                          const SizedBox(width: 8),
                          const SizedBox(
                              width: 10,
                              height: 10,
                              child: CircularProgressIndicator(strokeWidth: 1.5)),
                        ],
                      ],
                    ),
                    const SizedBox(height: 5),
                    Text(exam.liveNote!,
                        style: const TextStyle(fontSize: 11.5, height: 1.4)),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 12),
            if (exam.events.isEmpty)
              const EmptyState(
                icon: Icons.verified_user_outlined,
                title: 'No events',
                message: 'Nothing unusual has been detected in this session.',
              )
            else
              ...exam.events.reversed.map((event) => Padding(
                    padding: const EdgeInsets.only(bottom: 7),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 58,
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(
                            _time(event.timestampMs),
                            style: const TextStyle(
                                fontSize: 10, color: AppColors.textSecondary),
                          ),
                        ),
                        Icon(_eventIcon(event.type), size: 14, color: _severityColor(event.severity)),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(IntegrityEngine.labelFor(event.type),
                                  style: const TextStyle(
                                      fontSize: 11.5, fontWeight: FontWeight.w600)),
                              Text(event.detail,
                                  style: const TextStyle(
                                      fontSize: 10.5, color: AppColors.textSecondary)),
                            ],
                          ),
                        ),
                        Text('+${event.riskDelta.toStringAsFixed(1)}',
                            style: TextStyle(
                                fontSize: 10, color: _severityColor(event.severity))),
                      ],
                    ),
                  )),
          ],
        ),
      ),
    );
  }

  String _time(int ms) {
    final d = DateTime.fromMillisecondsSinceEpoch(ms);
    return '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
  }

  IconData _eventIcon(String type) {
    switch (type) {
      case 'lifecycle':
      case 'appSwitch':
        return Icons.open_in_new;
      case 'screenOff':
        return Icons.brightness_2_outlined;
      case 'splitScreen':
        return Icons.vertical_split;
      case 'pip':
        return Icons.picture_in_picture_alt;
      case 'overlay':
        return Icons.layers_outlined;
      case 'paste':
        return Icons.content_paste;
      case 'multiTouch':
      case 'longGesture':
        return Icons.touch_app;
      case 'volume':
        return Icons.volume_up;
      case 'screenshot':
        return Icons.screenshot_monitor;
      case 'debugger':
        return Icons.bug_report_outlined;
      case 'root':
        return Icons.admin_panel_settings_outlined;
      case 'noFace':
      case 'multipleFaces':
        return Icons.face_retouching_natural;
      default:
        return Icons.flag_outlined;
    }
  }

  Color _severityColor(String severity) {
    switch (severity) {
      case 'critical':
        return AppColors.danger;
      case 'high':
        return AppColors.danger;
      case 'medium':
        return AppColors.warning;
      case 'low':
        return AppColors.info;
      default:
        return AppColors.textSecondary;
    }
  }

  @override
  Widget build(BuildContext context) {
    final exam = ref.watch(examControllerProvider);
    if (exam == null) {
      return const Scaffold(body: Center(child: Text('No active exam.')));
    }

    ref.listen<ExamState?>(examControllerProvider, (previous, next) {
      if (next == null) return;
      if (next.warningSerial > _lastWarningSerial) {
        _showWarning(next);
      }
      if (next.phase == ExamPhase.submitted && !_navigated) {
        _navigated = true;
        _dialogsShown = false;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(builder: (_) => ResultsScreen(attemptId: next.attempt.id)),
          );
        });
      }
    });

    if (exam.phase == ExamPhase.submitted && !_navigated) {
      _navigated = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => ResultsScreen(attemptId: exam.attempt.id)),
        );
      });
    }
    if (!_dialogsShown) {
      _dialogsShown = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && exam.warningSerial > 0) _showWarning(exam);
      });
    }

    final sections = exam.paper.sections;
    final sectionIndex = _sectionIndex.clamp(0, sections.length - 1);
    final section = sections[sectionIndex];
    final isPractice = exam.attempt.mode == ExamMode.practice;
    final lowTime = exam.remainingSeconds <= 300 && !isPractice;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _confirmLeave(exam);
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.close),
            onPressed: () => _confirmLeave(exam),
          ),
          titleSpacing: 0,
          title: Row(
            children: [
              if (!isPractice)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: lowTime
                        ? AppColors.danger.withValues(alpha: 0.15)
                        : AppColors.surfaceHigh,
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(
                        color: lowTime ? AppColors.danger : AppColors.stroke),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.timer_outlined,
                          size: 14,
                          color: lowTime ? AppColors.danger : AppColors.textSecondary),
                      const SizedBox(width: 5),
                      Text(
                        AppUtils.formatClock(exam.remainingSeconds),
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          fontFeatures: const [FontFeature.tabularFigures()],
                          color: lowTime ? AppColors.danger : AppColors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                )
              else
                const Pill('Practice - untimed', color: AppColors.mathsLit),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${exam.paper.totalMarks} marks',
                  style: const TextStyle(
                      fontSize: 11.5, color: AppColors.textSecondary),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          actions: [
            if (!isPractice)
              IconButton(
                tooltip: 'Live monitor',
                onPressed: () => _openMonitor(exam),
                icon: Badge(
                  isLabelVisible: exam.risk > 0,
                  label: Text(exam.risk.round().toString(),
                      style: const TextStyle(fontSize: 8)),
                  child: Icon(
                    Icons.shield_outlined,
                    color: exam.risk >= 60
                        ? AppColors.danger
                        : exam.risk >= 30
                            ? AppColors.warning
                            : AppColors.textSecondary,
                  ),
                ),
              ),
            PopupMenuButton<String>(
              onSelected: (value) {
                if (value == 'submit') _confirmSubmit(exam);
                if (value == 'pause') ref.read(examControllerProvider.notifier).pauseOrResume();
              },
              itemBuilder: (context) => [
                const PopupMenuItem(value: 'submit', child: Text('Submit paper')),
                if (isPractice)
                  PopupMenuItem(
                    value: 'pause',
                    child: Text(exam.paused ? 'Resume practice' : 'Pause practice'),
                  ),
              ],
            ),
          ],
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(20),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: isPractice ? 0.5 : exam.progress,
                  minHeight: 4,
                  backgroundColor: AppColors.stroke,
                  color: lowTime ? AppColors.danger : accentFor(exam.paper.subjectId),
                ),
              ),
            ),
          ),
        ),
        body: Stack(
          children: [
            Listener(
              onPointerDown: (_) {
                _pointers++;
                if (_pointers >= 3) {
                  ref.read(examControllerProvider.notifier).onMultiTouch(_pointers);
                }
              },
              onPointerUp: (_) => _pointers = (_pointers - 1).clamp(0, 20),
              onPointerCancel: (_) => _pointers = (_pointers - 1).clamp(0, 20),
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onLongPress: () =>
                    ref.read(examControllerProvider.notifier).onLongGesture(),
                child: Column(
                  children: [
                    _sectionTabs(exam, sectionIndex),
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(14, 10, 14, 24),
                        children: [
                          _sectionHeader(section),
                          ...section.questions.map((q) {
                            _questionKeys.putIfAbsent(q.id, GlobalKey.new);
                            return _questionCard(exam, q, isPractice);
                          }),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              if (sectionIndex > 0)
                                Expanded(
                                  child: OutlinedButton(
                                    onPressed: () => setState(() => _sectionIndex--),
                                    child: const Text('Previous section'),
                                  ),
                                ),
                              if (sectionIndex > 0) const SizedBox(width: 10),
                              Expanded(
                                child: sectionIndex < sections.length - 1
                                    ? FilledButton(
                                        onPressed: () => setState(() => _sectionIndex++),
                                        child: Text('Next: ${sections[sectionIndex + 1].title}',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis),
                                      )
                                    : FilledButton.icon(
                                        onPressed: () => _confirmSubmit(exam),
                                        icon: const Icon(Icons.check, size: 18),
                                        label: const Text('Submit paper'),
                                      ),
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
            if (exam.paused)
              Positioned.fill(
                child: Container(
                  color: AppColors.background.withValues(alpha: 0.94),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.pause_circle_outline,
                            size: 64, color: AppColors.mathsLit),
                        const SizedBox(height: 14),
                        const Text('Practice paused',
                            style:
                                TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                        const SizedBox(height: 6),
                        const Text('Pausing is only allowed outside exam mode.',
                            style: TextStyle(
                                fontSize: 12.5, color: AppColors.textSecondary)),
                        const SizedBox(height: 20),
                        FilledButton.icon(
                          onPressed: () =>
                              ref.read(examControllerProvider.notifier).pauseOrResume(),
                          icon: const Icon(Icons.play_arrow),
                          label: const Text('Resume'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            if (exam.submitting)
              Positioned.fill(
                child: Container(
                  color: AppColors.background.withValues(alpha: 0.8),
                  child: const Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CircularProgressIndicator(),
                        SizedBox(height: 12),
                        Text('Marking and saving...',
                            style: TextStyle(color: AppColors.textSecondary)),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
        bottomNavigationBar: Container(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 10),
          decoration: const BoxDecoration(
            color: AppColors.surface,
            border: Border(top: BorderSide(color: AppColors.stroke)),
          ),
          child: SafeArea(
            top: false,
            child: Row(
              children: [
                _footerStat('Answered',
                    '${exam.attempt.answeredCount}/${exam.paper.allQuestions.length}'),
                const SizedBox(width: 14),
                _footerStat('Flagged', '${exam.attempt.flagged.length}'),
                const Spacer(),
                if (!isPractice) ...[
                  RiskChip(risk: exam.risk, compact: true),
                  const SizedBox(width: 8),
                ],
                OutlinedButton.icon(
                  onPressed: () => _openPalette(exam),
                  icon: const Icon(Icons.grid_view_rounded, size: 16),
                  label: const Text('Palette'),
                  style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 40),
                      padding: const EdgeInsets.symmetric(horizontal: 10)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _footerStat(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(value,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800)),
        Text(label,
            style: const TextStyle(fontSize: 9.5, color: AppColors.textSecondary)),
      ],
    );
  }

  Widget _sectionTabs(ExamState exam, int current) {
    final accent = accentFor(exam.paper.subjectId);
    return SizedBox(
      height: 44,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        itemCount: exam.paper.sections.length,
        itemBuilder: (context, i) {
          final section = exam.paper.sections[i];
          final selected = i == current;
          var answered = 0;
          for (final q in section.questions) {
            if (exam.attempt.answers[q.id]?.isAnswered ?? false) answered++;
          }
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: GestureDetector(
              onTap: () => setState(() => _sectionIndex = i),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: selected ? accent.withValues(alpha: 0.16) : AppColors.surface,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                      color: selected ? accent.withValues(alpha: 0.6) : AppColors.stroke),
                ),
                child: Center(
                  child: Text(
                    '${_shortTitle(section.title)}  $answered/${section.questions.length}',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                      color: selected ? accent : AppColors.textSecondary,
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  String _shortTitle(String title) {
    if (title.length <= 22) return title;
    return '${title.substring(0, 20)}...';
  }

  Widget _sectionHeader(PaperSection section) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AppCard(
        padding: const EdgeInsets.all(13),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(section.title,
                      style: const TextStyle(
                          fontSize: 13.5, fontWeight: FontWeight.w700)),
                ),
                Pill('${section.marks} marks', color: AppColors.textSecondary),
              ],
            ),
            if (section.instructions.trim().isNotEmpty) ...[
              const SizedBox(height: 7),
              Text(section.instructions,
                  style: const TextStyle(
                      fontSize: 12, color: AppColors.textSecondary, height: 1.5)),
            ],
          ],
        ),
      ),
    );
  }

  Widget _questionCard(ExamState exam, QuestionItem q, bool practice) {
    final answer = exam.attempt.answers[q.id] ?? const AnswerRecord();
    final flagged = exam.attempt.flagged.contains(q.id);
    final accent = accentFor(exam.paper.subjectId);
    final showWordCount = q.type == QuestionType.essay ||
        q.prompt.toLowerCase().contains('words') ||
        q.prompt.toLowerCase().contains('summary');

    return Container(
      key: _questionKeys[q.id],
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: flagged
              ? AppColors.warning.withValues(alpha: 0.6)
              : answer.isAnswered
                  ? const Color(0xFF2A3A33)
                  : AppColors.stroke,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(q.number,
                  style: TextStyle(
                      fontSize: 13, fontWeight: FontWeight.w800, color: accent)),
              const SizedBox(width: 8),
              Pill('${q.marks} ${q.marks == 1 ? 'mark' : 'marks'}',
                  color: AppColors.textSecondary),
              if (q.timeGuideSeconds != null)
                Padding(
                  padding: const EdgeInsets.only(left: 6),
                  child: Pill('~${(q.timeGuideSeconds! / 60).ceil()} min',
                      color: AppColors.textSecondary),
                ),
              const SizedBox(width: 6),
              Flexible(
                child: Pill(
                  q.memo.topic.trim().isEmpty ? 'General' : q.memo.topic,
                  color: AppColors.consumer,
                ),
              ),
              const Spacer(),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: flagged ? 'Remove flag' : 'Flag for review',
                onPressed: () =>
                    ref.read(examControllerProvider.notifier).toggleFlag(q.id),
                icon: Icon(
                  flagged ? Icons.flag : Icons.flag_outlined,
                  size: 18,
                  color: flagged ? AppColors.warning : AppColors.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(q.prompt,
              style: const TextStyle(fontSize: 13.5, height: 1.5)),
          if (q.table != null) ...[
            const SizedBox(height: 10),
            _DataTableWidget(rows: q.table!),
          ],
          const SizedBox(height: 12),
          if (q.type == QuestionType.mcq)
            ...List.generate(q.options.length, (i) {
              final selected = answer.selectedIndex == i;
              return Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () =>
                      ref.read(examControllerProvider.notifier).selectOption(q.id, i),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                    decoration: BoxDecoration(
                      color: selected
                          ? accent.withValues(alpha: 0.14)
                          : AppColors.surfaceHigh,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                          color: selected ? accent : AppColors.stroke),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 22,
                          height: 22,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: selected ? accent : Colors.transparent,
                            border: Border.all(
                                color: selected ? accent : AppColors.stroke),
                          ),
                          child: Text(String.fromCharCode(65 + i),
                              style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: selected
                                      ? AppColors.background
                                      : AppColors.textSecondary)),
                        ),
                        const SizedBox(width: 9),
                        Expanded(
                          child: Text(q.options[i],
                              style: const TextStyle(fontSize: 12.5, height: 1.35)),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            })
          else
            _ExamAnswerField(
              key: ValueKey(q.id),
              question: q,
              initialText: answer.text,
              practice: practice,
              showWordCount: showWordCount,
              onChanged: (text) =>
                  ref.read(examControllerProvider.notifier).setText(q.id, text),
              onPasteAttempt: (text) =>
                  ref.read(examControllerProvider.notifier).onPasteAttempt(text),
            ),
        ],
      ),
    );
  }
}

class _ExamAnswerField extends StatefulWidget {
  const _ExamAnswerField({
    super.key,
    required this.question,
    required this.initialText,
    required this.onChanged,
    required this.onPasteAttempt,
    required this.practice,
    required this.showWordCount,
  });

  final QuestionItem question;
  final String initialText;
  final ValueChanged<String> onChanged;
  final ValueChanged<String> onPasteAttempt;
  final bool practice;
  final bool showWordCount;

  @override
  State<_ExamAnswerField> createState() => _ExamAnswerFieldState();
}

class _ExamAnswerFieldState extends State<_ExamAnswerField> {
  late final TextEditingController _controller;
  int _lastLength = 0;
  int _lastChangeMs = 0;
  bool _pasteFlagged = false;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialText);
    _lastLength = widget.initialText.length;
    _controller.addListener(_onTextChanged);
  }

  void _onTextChanged() {
    final text = _controller.text;
    final now = DateTime.now().millisecondsSinceEpoch;
    final delta = text.length - _lastLength;
    if (delta > 18 && now - _lastChangeMs < 400 && !_pasteFlagged) {
      _pasteFlagged = true;
      widget.onPasteAttempt(text);
    }
    _lastLength = text.length;
    _lastChangeMs = now;
    setState(() {});
    widget.onChanged(text);
  }

  @override
  void dispose() {
    _controller.removeListener(_onTextChanged);
    _controller.dispose();
    super.dispose();
  }

  int get _words {
    final trimmed = _controller.text.trim();
    if (trimmed.isEmpty) return 0;
    return trimmed.split(RegExp(r'\s+')).length;
  }

  @override
  Widget build(BuildContext context) {
    final q = widget.question;
    final lines = q.type == QuestionType.essay
        ? 9
        : q.marks >= 6
            ? 5
            : 2;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: _controller,
          minLines: lines,
          maxLines: null,
          keyboardType: TextInputType.multiline,
          textCapitalization: TextCapitalization.sentences,
          enableInteractiveSelection: false,
          contextMenuBuilder: (context, editableTextState) => const SizedBox.shrink(),
          decoration: InputDecoration(
            hintText: q.type == QuestionType.essay
                ? 'Write your essay here...'
                : 'Write your answer here...',
            hintStyle: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
            contentPadding: const EdgeInsets.all(12),
          ),
          style: const TextStyle(fontSize: 13, height: 1.5),
        ),
        const SizedBox(height: 5),
        Row(
          children: [
            const Icon(Icons.lock_outline, size: 11, color: AppColors.textSecondary),
            const SizedBox(width: 4),
            const Text('Copy, cut and paste are blocked in this field.',
                style: TextStyle(fontSize: 9.5, color: AppColors.textSecondary)),
            const Spacer(),
            if (widget.showWordCount)
              Text(
                '$_words words',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: titleWordTarget(q)
                      ? AppColors.success
                      : AppColors.textSecondary,
                ),
              ),
          ],
        ),
      ],
    );
  }

  bool titleWordTarget(QuestionItem q) {
    final text = q.prompt.toLowerCase();
    if (text.contains('90-110') || text.contains('90 - 110')) {
      return _words >= 90 && _words <= 110;
    }
    if (text.contains('400-450') || text.contains('400 - 450')) {
      return _words >= 400 && _words <= 450;
    }
    if (text.contains('180-200')) {
      return _words >= 180 && _words <= 200;
    }
    return false;
  }
}

class _DataTableWidget extends StatelessWidget {
  const _DataTableWidget({required this.rows});

  final List<List<String>> rows;

  @override
  Widget build(BuildContext context) {
    if (rows.isEmpty) return const SizedBox();
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.stroke),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Table(
          border: const TableBorder(
            horizontalInside: BorderSide(color: AppColors.stroke, width: 0.5),
            verticalInside: BorderSide(color: AppColors.stroke, width: 0.5),
          ),
          children: List.generate(rows.length, (r) {
            final row = rows[r];
            return TableRow(
              decoration: BoxDecoration(
                color: r == 0 ? AppColors.surfaceHigh : AppColors.surface,
              ),
              children: List.generate(row.length, (c) {
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
                  child: Text(
                    row[c],
                    style: TextStyle(
                      fontSize: 11,
                      height: 1.3,
                      fontWeight: r == 0 ? FontWeight.w700 : FontWeight.w400,
                      color: r == 0 ? AppColors.textPrimary : AppColors.textSecondary,
                    ),
                  ),
                );
              }),
            );
          }),
        ),
      ),
    );
  }
}

class _PaletteSheet extends StatelessWidget {
  const _PaletteSheet({required this.exam, required this.onSelect});

  final ExamState exam;
  final void Function(int sectionIndex, int questionIndex) onSelect;

  @override
  Widget build(BuildContext context) {
    final accent = accentFor(exam.paper.subjectId);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 20),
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
            Row(
              children: [
                const Text('Question palette',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                const Spacer(),
                _legend(AppColors.mathsLit, 'Answered'),
                const SizedBox(width: 8),
                _legend(AppColors.warning, 'Flagged'),
              ],
            ),
            const SizedBox(height: 6),
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: List.generate(exam.paper.sections.length, (si) {
                    final section = exam.paper.sections[si];
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 10, bottom: 6),
                          child: Text(section.title,
                              style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textSecondary)),
                        ),
                        Wrap(
                          spacing: 7,
                          runSpacing: 7,
                          children: List.generate(section.questions.length, (qi) {
                            final q = section.questions[qi];
                            final answered =
                                exam.attempt.answers[q.id]?.isAnswered ?? false;
                            final flagged = exam.attempt.flagged.contains(q.id);
                            return InkWell(
                              onTap: () => onSelect(si, qi),
                              borderRadius: BorderRadius.circular(8),
                              child: Container(
                                width: 46,
                                height: 40,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: flagged
                                      ? AppColors.warning.withValues(alpha: 0.16)
                                      : answered
                                          ? AppColors.mathsLit.withValues(alpha: 0.14)
                                          : AppColors.surfaceHigh,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: flagged
                                        ? AppColors.warning
                                        : answered
                                            ? AppColors.mathsLit.withValues(alpha: 0.5)
                                            : AppColors.stroke,
                                  ),
                                ),
                                child: Text(q.number,
                                    style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w700,
                                        color: answered
                                            ? AppColors.mathsLit
                                            : AppColors.textSecondary)),
                              ),
                            );
                          }),
                        ),
                      ],
                    );
                  }),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Pill('${exam.attempt.answeredCount} answered', color: accent),
                const SizedBox(width: 8),
                Pill('${exam.paper.allQuestions.length - exam.attempt.answeredCount} left',
                    color: AppColors.textSecondary),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _legend(Color color, String label) => Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(2)),
          ),
          const SizedBox(width: 4),
          Text(label,
              style: const TextStyle(fontSize: 9.5, color: AppColors.textSecondary)),
        ],
      );
}
