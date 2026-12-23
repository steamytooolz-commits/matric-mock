import 'package:material_ui/material_ui.dart';

import '../../ai/thinking.dart';
import '../../core/theme.dart';
import 'common.dart';

/// Live view of an AI run: current stage, streamed text, tokens, time left.
///
/// It shows what the endpoint really sends. When a provider sends no reasoning
/// the panel says so. It never makes up text.
class ThinkingPanel extends StatelessWidget {
  const ThinkingPanel({
    super.key,
    required this.tracker,
    this.accent = AppColors.info,
    this.title = 'AI is working',
    this.showExcerpt = true,
  });

  final ThinkingTracker tracker;
  final Color accent;
  final String title;
  final bool showExcerpt;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: tracker,
      builder: (context, _) {
        final left = tracker.remainingSeconds;
        final progress = tracker.budget.progressAt(DateTime.now());
        final timeColor = left <= 60
            ? AppColors.danger
            : left <= 180
                ? AppColors.warning
                : AppColors.success;
        return AppCard(
          accent: accent,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    tracker.finished ? Icons.check_circle_outline : Icons.auto_awesome,
                    size: 18,
                    color: tracker.finished ? AppColors.success : accent,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(title,
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                  ),
                  Pill(_clock(left), color: timeColor, icon: Icons.timer_outlined),
                ],
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: tracker.finished ? 1 : progress,
                  minHeight: 5,
                  backgroundColor: AppColors.stroke,
                  valueColor: AlwaysStoppedAnimation<Color>(
                      tracker.finished ? AppColors.success : accent),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${tracker.budget.minutes} min budget - ${tracker.elapsedSeconds ~/ 60} min '
                '${tracker.elapsedSeconds % 60} s used',
                style: const TextStyle(fontSize: 10.5, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 12),
              _StageList(tracker: tracker, accent: accent),
              if (showExcerpt && tracker.excerpt.trim().isNotEmpty) ...[
                const SizedBox(height: 10),
                _Excerpt(
                  title: 'Live text from the model',
                  text: tracker.excerpt,
                  accent: accent,
                ),
              ],
              if (tracker.reasoningFromProvider && tracker.reasoningSummary.trim().isNotEmpty) ...[
                const SizedBox(height: 10),
                _Excerpt(
                  title: 'Reasoning the provider sent (summary, not verbatim '
                      'chain-of-thought)',
                  text: tracker.reasoningSummary,
                  accent: AppColors.consumer,
                ),
              ],
              if (!tracker.reasoningFromProvider && !tracker.finished) ...[
                const SizedBox(height: 8),
                const Text(
                  'This provider has sent no reasoning text. The panel shows content only.',
                  style: TextStyle(fontSize: 10, color: AppColors.textSecondary),
                ),
              ],
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  Pill('${_tokens(tracker.totalTokens)} tokens', color: AppColors.textSecondary),
                  Pill('${tracker.requests} request(s)', color: AppColors.textSecondary),
                  if (tracker.retries > 0)
                    Pill('${tracker.retries} retry', color: AppColors.warning),
                  if (tracker.attempts > 1)
                    Pill('attempt ${tracker.attempts}', color: AppColors.warning),
                  Pill(tracker.model, color: accent),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  static String _clock(int seconds) {
    if (seconds <= 0) return '00:00 left';
    final m = seconds ~/ 60;
    final s = seconds % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')} left';
  }

  static String _tokens(int tokens) {
    if (tokens >= 1000) return '${(tokens / 1000).toStringAsFixed(1)}k';
    return '$tokens';
  }
}

class _StageList extends StatelessWidget {
  const _StageList({required this.tracker, required this.accent});

  final ThinkingTracker tracker;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final spans = tracker.stages;
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < spans.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Container(
                    width: 9,
                    height: 9,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: spans[i].endedAtMs == null ? accent : AppColors.success,
                      border: Border.all(
                        color: spans[i].endedAtMs == null
                            ? accent.withValues(alpha: 0.4)
                            : AppColors.success,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        spans[i].label,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight:
                              spans[i].endedAtMs == null ? FontWeight.w700 : FontWeight.w500,
                          color: spans[i].endedAtMs == null
                              ? AppColors.textPrimary
                              : AppColors.textSecondary,
                        ),
                      ),
                      if (spans[i].note != null && spans[i].note!.isNotEmpty)
                        Text(
                          spans[i].note!,
                          style: const TextStyle(
                              fontSize: 10, color: AppColors.textSecondary, height: 1.3),
                        ),
                    ],
                  ),
                ),
                Text(
                  _duration(spans[i].durationMs(nowMs)),
                  style: const TextStyle(fontSize: 10, color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
      ],
    );
  }

  static String _duration(int ms) {
    if (ms <= 0) return '';
    if (ms < 1000) return '$ms ms';
    final s = ms / 1000;
    if (s < 60) return '${s.toStringAsFixed(1)} s';
    return '${(s / 60).floor()}m ${(s % 60).round()}s';
  }
}

class _Excerpt extends StatelessWidget {
  const _Excerpt({required this.title, required this.text, required this.accent});

  final String title;
  final String text;
  final String accent;

  @override
  Widget build(BuildContext context) {
    final shown = text.length > 700 ? text.substring(text.length - 700) : text;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: accent.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w700, color: accent)),
          const SizedBox(height: 4),
          Text(
            shown,
            maxLines: 10,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 9.5,
              height: 1.35,
              color: AppColors.textSecondary,
              fontFamily: 'monospace',
            ),
          ),
        ],
      ),
    );
  }
}
