import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/theme.dart';
import '../data/models.dart';
import '../state/exam_controller.dart';
import '../state/providers.dart';
import 'screens/exam_screen.dart';

void showSnack(BuildContext context, String message, {bool error = false}) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(message),
      backgroundColor: error ? AppColors.danger.withValues(alpha: 0.9) : null,
    ),
  );
}

Future<bool> confirm(
  BuildContext context, {
  required String title,
  required String message,
  String confirmLabel = 'Continue',
  bool destructive = false,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      backgroundColor: AppColors.surface,
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: destructive
              ? FilledButton.styleFrom(backgroundColor: AppColors.danger)
              : null,
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return result ?? false;
}

Future<void> startExamSession(
  BuildContext context,
  WidgetRef ref,
  Paper paper,
  ExamMode mode,
) async {
  final controller = ref.read(examControllerProvider.notifier);
  await controller.start(paper: paper, mode: mode);
  if (!context.mounted) return;
  await Navigator.of(context).push(
    MaterialPageRoute(builder: (_) => const ExamScreen()),
  );
}

Future<void> resumeExamSession(
  BuildContext context,
  WidgetRef ref,
  ExamAttempt attempt,
) async {
  final paper = await ref.read(databaseProvider).paper(attempt.paperId);
  if (!context.mounted) return;
  if (paper == null) {
    showSnack(context, 'The paper for this exam was deleted.', error: true);
    return;
  }
  final controller = ref.read(examControllerProvider.notifier);
  await controller.resume(paper: paper, attempt: attempt);
  if (!context.mounted) return;
  await Navigator.of(context).push(
    MaterialPageRoute(builder: (_) => const ExamScreen()),
  );
}
