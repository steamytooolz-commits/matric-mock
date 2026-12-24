import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../ai/ai_client.dart';
import '../ai/exam_setter.dart';
import '../ai/live_moderator.dart';
import '../ai/marker.dart';
import '../ai/proctor.dart';
import '../ai/reviewer.dart';
import '../ai/thinking.dart';
import '../data/caps_data.dart';
import '../data/database.dart';
import '../data/models.dart';
import '../data/settings.dart';
import '../services/gamification.dart';
import '../services/pdf_service.dart';

/// Overridden in main() with settings loaded from SQLite before the first frame.
final preloadedSettingsProvider = Provider<AppSettings>((ref) => AppSettings());

final databaseProvider = Provider<AppDatabase>((ref) => AppDatabase.instance);

final pdfServiceProvider = Provider<PdfService>((ref) => PdfService());

class SettingsController extends Notifier<AppSettings> {
  late SettingsStore _store;

  @override
  AppSettings build() {
    _store = SettingsStore(ref.read(databaseProvider));
    return ref.read(preloadedSettingsProvider);
  }

  Future<void> save(AppSettings next) async {
    state = next;
    await _store.save(next);
  }

  Future<void> update(void Function(AppSettings settings) change) async {
    final next = state.copy();
    change(next);
    await save(next);
  }

  Future<void> completeOnboarding({required String learnerName, required String grade}) async {
    await update((s) {
      s.onboardingComplete = true;
      if (learnerName.trim().isNotEmpty) s.learnerName = learnerName.trim();
      s.grade = grade;
    });
  }
}

final settingsProvider =
    NotifierProvider<SettingsController, AppSettings>(SettingsController.new);

final aiClientProvider = Provider<AiClient>((ref) {
  final settings = ref.watch(settingsProvider);
  final client = AiClient(
    baseUrl: settings.baseUrl,
    apiKey: settings.apiKey,
    requestTimeout: const Duration(seconds: 150),
  );
  ref.onDispose(client.close);
  return client;
});

final thinkingLogProvider = FutureProvider.family<GenerationLog?, String>((ref, id) async {
  return ref.watch(databaseProvider).log(id);
});

final paperLogsProvider =
    FutureProvider.family<List<GenerationLog>, String>((ref, paperId) async {
  return ref.watch(databaseProvider).logs(paperId: paperId, limit: 20);
});

final recentLogsProvider = FutureProvider<List<GenerationLog>>((ref) async {
  return ref.watch(databaseProvider).logs(limit: 30);
});

final examSetterProvider = Provider<ExamSetterService>((ref) => ExamSetterService(
      ref.watch(aiClientProvider),
      ref.watch(settingsProvider),
    ));

final reviewerProvider = Provider<ReviewerService>((ref) => ReviewerService(
      ref.watch(aiClientProvider),
      ref.watch(settingsProvider),
    ));

final proctorProvider = Provider<ProctorService>((ref) => ProctorService(
      ref.watch(aiClientProvider),
      ref.watch(settingsProvider),
    ));

final markerProvider = Provider<MarkerService>((ref) => MarkerService(
      ref.watch(aiClientProvider),
      ref.watch(settingsProvider),
    ));

final liveModeratorProvider = Provider<LiveModeratorService>((ref) => LiveModeratorService(
      ref.watch(aiClientProvider),
      ref.watch(settingsProvider),
    ));

final subjectPapersProvider = FutureProvider.family<List<Paper>, String>((ref, subjectId) async {
  final db = ref.watch(databaseProvider);
  final papers = await db.papers(subjectId: subjectId);
  return papers;
});

final paperProvider = FutureProvider.family<Paper?, String>((ref, paperId) async {
  final db = ref.watch(databaseProvider);
  return db.paper(paperId);
});

final allAttemptsProvider = FutureProvider<List<ExamAttempt>>((ref) async {
  final db = ref.watch(databaseProvider);
  return db.attempts(limit: 300);
});

final submittedAttemptsProvider = FutureProvider<List<ExamAttempt>>((ref) async {
  final db = ref.watch(databaseProvider);
  return db.submittedAttempts(limit: 300);
});

class SubjectReadiness {
  const SubjectReadiness(this.subject, this.average, this.attempts, this.lastScore, this.papersDone);

  final SubjectSpec subject;
  final double? average;
  final int attempts;
  final double? lastScore;
  final int papersDone;

  double get readiness => average ?? 0;
}

class DashboardData {
  const DashboardData({
    required this.stats,
    required this.readiness,
    required this.recent,
    required this.activeAttempt,
    required this.daysToNovember,
    required this.paperCount,
  });

  final LearnerStats stats;
  final List<SubjectReadiness> readiness;
  final List<ExamAttempt> recent;
  final ExamAttempt? activeAttempt;
  final int daysToNovember;
  final int paperCount;
}

final dashboardProvider = FutureProvider<DashboardData>((ref) async {
  final db = ref.watch(databaseProvider);
  final attempts = await db.attempts(limit: 300);
  final submitted = attempts.where((a) => a.submitted).toList();
  final stats = Gamification.stats(attempts);

  final readiness = <SubjectReadiness>[];
  for (final subject in CapsData.subjects) {
    final subjectAttempts = submitted.where((a) => a.subjectId == subject.id).toList();
    final exams = subjectAttempts.where((a) => a.mode == ExamMode.exam).toList();
    final scores = subjectAttempts.map((a) => a.percentage).toList();
    final avg = scores.isEmpty ? null : scores.reduce((a, b) => a + b) / scores.length;
    readiness.add(SubjectReadiness(
      subject,
      avg,
      subjectAttempts.length,
      scores.isEmpty ? null : scores.first,
      exams.length,
    ));
  }

  var paperCount = 0;
  for (final s in CapsData.subjects) {
    paperCount += (await db.papers(subjectId: s.id)).length;
  }

  final active = await db.activeExamAttempt();

  return DashboardData(
    stats: stats,
    readiness: readiness,
    recent: attempts.take(6).toList(),
    activeAttempt: active,
    daysToNovember: DateTime.now().month == 11 ? 0 : _daysToNovember(),
    paperCount: paperCount,
  );
});

int _daysToNovember() {
  final now = DateTime.now();
  var target = DateTime(now.year, 11, 1);
  if (now.isAfter(target)) target = DateTime(now.year + 1, 11, 1);
  return target.difference(DateTime(now.year, now.month, now.day)).inDays;
}

final attemptProvider = FutureProvider.family<ExamAttempt?, String>((ref, id) async {
  final db = ref.watch(databaseProvider);
  return db.attempt(id);
});

final proctorEventsProvider = FutureProvider.family<List<ProctorEvent>, String>((ref, attemptId) async {
  final db = ref.watch(databaseProvider);
  return db.events(attemptId);
});

/// All papers for a subject with an AI-generated paper count, used by library.
final paperLibraryProvider = FutureProvider.family<List<Paper>, String>((ref, subjectId) async {
  final db = ref.watch(databaseProvider);
  return db.papers(subjectId: subjectId);
});
