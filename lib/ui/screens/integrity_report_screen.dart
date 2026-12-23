import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme.dart';
import '../../core/utils.dart';
import '../../data/models.dart';
import '../../services/integrity_engine.dart';
import '../../state/providers.dart';
import '../helpers.dart';
import '../widgets/common.dart';

class IntegrityReportScreen extends ConsumerStatefulWidget {
  const IntegrityReportScreen({super.key, required this.attemptId});

  final String attemptId;

  @override
  ConsumerState<IntegrityReportScreen> createState() =>
      _IntegrityReportScreenState();
}

class _IntegrityReportScreenState extends ConsumerState<IntegrityReportScreen> {
  bool _busy = false;

  Future<void> _export(ExamAttempt attempt) async {
    final paper = await ref.read(databaseProvider).paper(attempt.paperId);
    if (paper == null) {
      if (mounted) showSnack(context, 'The paper was deleted.', error: true);
      return;
    }
    setState(() => _busy = true);
    try {
      final pdf = ref.read(pdfServiceProvider);
      final file = await pdf.integrityReport(attempt, paper);
      if (mounted) {
        showSnack(context, 'Saved to ${file.path}');
        await pdf.share(file, subject: 'Integrity report');
      }
    } catch (e) {
      if (mounted) showSnack(context, '$e', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(attemptProvider(widget.attemptId));
    final attempt = async.value;
    if (attempt == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Integrity report')),
        body: async.isLoading
            ? const Center(child: CircularProgressIndicator())
            : const EmptyState(
                icon: Icons.shield_outlined,
                title: 'No report',
                message: 'This attempt has no integrity data.',
              ),
      );
    }
    final report = attempt.integrity;
    final risk = report?.riskScore ?? 0;
    final color = risk < 30
        ? AppColors.success
        : risk < 60
            ? AppColors.warning
            : AppColors.danger;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Integrity report'),
        actions: [
          IconButton(
            onPressed: _busy ? null : () => _export(attempt),
            icon: const Icon(Icons.picture_as_pdf),
            tooltip: 'Export PDF',
          ),
        ],
      ),
      body: report == null
          ? const EmptyState(
              icon: Icons.verified_user_outlined,
              title: 'No events recorded',
              message: 'This attempt was completed before monitoring started, or it '
                  'was a practice session.',
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
              children: [
                AppCard(
                  accent: color,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            report.rating == 'clean'
                                ? Icons.verified_user
                                : Icons.gpp_maybe,
                            color: color,
                            size: 26,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  IntegrityEngine.ratingLabel(report.rating),
                                  style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w800,
                                      color: color),
                                ),
                                Text(
                                  '${report.events.length} events - risk ${risk.round()}/100',
                                  style: const TextStyle(
                                      fontSize: 11, color: AppColors.textSecondary),
                                ),
                              ],
                            ),
                          ),
                          if (report.autoSubmitted)
                            const Pill('Auto-submitted', color: AppColors.danger),
                        ],
                      ),
                      const SizedBox(height: 12),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: risk / 100,
                          minHeight: 8,
                          backgroundColor: AppColors.stroke,
                          color: color,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(report.summary,
                          style: const TextStyle(fontSize: 12, height: 1.45)),
                      const SizedBox(height: 8),
                      Text(
                        'Generated ${AppUtils.formatDateTime(DateTime.fromMillisecondsSinceEpoch(report.generatedAtMs))}',
                        style: const TextStyle(
                            fontSize: 10, color: AppColors.textSecondary),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                SectionHeader('What was monitored'),
                AppCard(
                  child: Text(
                    'FLAG_SECURE blocked screenshots and screen recording. The app logged '
                    'leaving the app, screen-off, app switches, split screen, '
                    'picture-in-picture, overlays, display changes, rotation, keyboard changes, '
                    'paste attempts, extra fingers, long gestures, volume keys and screenshot '
                    'attempts. When enabled, it also checked the device for debuggers, root '
                    'and emulators, and ran an optional on-device presence check.',
                    style: TextStyle(
                        fontSize: 11.5,
                        color: AppColors.textSecondary.withValues(alpha: 0.95),
                        height: 1.5),
                  ),
                ),
                const SizedBox(height: 14),
                SectionHeader('Event timeline'),
                if (report.events.isEmpty)
                  const AppCard(
                    child: Text('No events were recorded.',
                        style: TextStyle(fontSize: 12)),
                  )
                else
                  ...report.events.map((e) => _eventTile(e)),
                const SizedBox(height: 12),
                Text(
                  'A flag is a signal for review, not proof of dishonesty. Reports stay on '
                  'this device and are only shared when you export them.',
                  style: TextStyle(
                      fontSize: 10.5,
                      color: AppColors.textSecondary.withValues(alpha: 0.9),
                      height: 1.4),
                ),
              ],
            ),
    );
  }

  Widget _eventTile(ProctorEvent e) {
    final color = e.severity == 'critical' || e.severity == 'high'
        ? AppColors.danger
        : e.severity == 'medium'
            ? AppColors.warning
            : AppColors.info;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: AppCard(
        padding: const EdgeInsets.all(11),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 4,
              height: 34,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(IntegrityEngine.labelFor(e.type),
                            style: const TextStyle(
                                fontSize: 12, fontWeight: FontWeight.w700)),
                      ),
                      Text('+${e.riskDelta.toStringAsFixed(1)}',
                          style: TextStyle(fontSize: 10.5, color: color)),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(e.detail,
                      style: const TextStyle(
                          fontSize: 10.5, color: AppColors.textSecondary)),
                  Text(
                    AppUtils.formatDateTime(
                        DateTime.fromMillisecondsSinceEpoch(e.timestampMs)),
                    style: const TextStyle(
                        fontSize: 9.5, color: AppColors.textSecondary),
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
