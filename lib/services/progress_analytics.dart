import '../data/caps_data.dart';
import '../data/models.dart';

/// One marked attempt as a point on a progress trend line.
class AttemptPoint {
  const AttemptPoint({
    required this.timestampMs,
    required this.percentage,
    required this.score,
    required this.totalMarks,
    required this.mode,
  });

  final int timestampMs;
  final double percentage;
  final double score;
  final int totalMarks;
  final String mode; // Exam or Practice
}

/// Progress for one official paper of a subject (or the practice drills).
class PaperProgress {
  const PaperProgress({
    required this.subjectId,
    required this.paperNumber,
    required this.title,
    required this.points,
  });

  final String subjectId;
  final int paperNumber;
  final String title;
  final List<AttemptPoint> points; // oldest first

  int get attempts => points.length;

  double? get latestMark => points.isEmpty ? null : points.last.percentage;

  double? get bestMark =>
      points.isEmpty ? null : points.map((p) => p.percentage).reduce((a, b) => a > b ? a : b);

  double? get averagePercentage => points.isEmpty
      ? null
      : points.map((p) => p.percentage).reduce((a, b) => a + b) / points.length;

  List<double> get trend => points.map((p) => p.percentage).toList();

  String get label => paperNumber <= 0 ? 'Practice drills' : 'Paper $paperNumber';
}

/// Progress for one subject: all its attempts plus one row per paper.
class SubjectProgress {
  const SubjectProgress({
    required this.subject,
    required this.points,
    required this.papers,
  });

  final SubjectSpec subject;
  final List<AttemptPoint> points; // oldest first
  final List<PaperProgress> papers;

  int get attempts => points.length;

  double? get latestMark => points.isEmpty ? null : points.last.percentage;

  double? get bestMark =>
      points.isEmpty ? null : points.map((p) => p.percentage).reduce((a, b) => a > b ? a : b);

  double? get averagePercentage => points.isEmpty
      ? null
      : points.map((p) => p.percentage).reduce((a, b) => a + b) / points.length;

  List<double> get trend => points.map((p) => p.percentage).toList();
}

/// Everything the progress dashboard needs. [isEmpty] drives the empty state.
class ProgressDashboard {
  const ProgressDashboard({
    required this.subjects,
    required this.attemptCount,
    required this.overallAverage,
    required this.overallTrend,
  });

  final List<SubjectProgress> subjects;
  final int attemptCount;
  final double? overallAverage;
  final List<double> overallTrend; // oldest first

  bool get isEmpty => attemptCount == 0;

  int get paperCount =>
      subjects.fold<int>(0, (sum, s) => sum + s.papers.length);
}

class ProgressAnalytics {
  ProgressAnalytics._();

  static int _stamp(ExamAttempt a) => a.submittedAtMs ?? a.startedAtMs;

  static AttemptPoint _point(ExamAttempt a) {
    final raw = a.percentage.isFinite ? a.percentage : 0.0;
    return AttemptPoint(
      timestampMs: _stamp(a),
      percentage: raw.clamp(0.0, 100.0).toDouble(),
      score: a.score ?? 0,
      totalMarks: a.totalMarks,
      mode: a.mode == ExamMode.exam ? 'Exam' : 'Practice',
    );
  }

  static int _paperNumber(ExamAttempt a, Map<String, Paper> papersById) {
    if (a.mode == ExamMode.practice || a.paperId == 'practice') return 0;
    if (a.paperNumber > 0) return a.paperNumber;
    return papersById[a.paperId]?.paperNumber ?? 0;
  }

  /// Builds the progress dashboard from the local attempt history.
  static ProgressDashboard build({
    required Iterable<ExamAttempt> attempts,
    Map<String, Paper> papersById = const {},
    List<SubjectSpec> subjects = CapsData.subjects,
  }) {
    final submitted = attempts.where((a) => a.submitted).toList()
      ..sort((a, b) => _stamp(a).compareTo(_stamp(b)));
    if (submitted.isEmpty) {
      return const ProgressDashboard(
        subjects: [],
        attemptCount: 0,
        overallAverage: null,
        overallTrend: [],
      );
    }

    final bySubject = <String, List<ExamAttempt>>{};
    for (final a in submitted) {
      bySubject.putIfAbsent(a.subjectId, () => []).add(a);
    }

    final out = <SubjectProgress>[];
    for (final spec in subjects) {
      final list = bySubject[spec.id];
      if (list == null || list.isEmpty) continue;
      final groups = <int, List<ExamAttempt>>{};
      for (final a in list) {
        final number = _paperNumber(a, papersById);
        groups.putIfAbsent(number, () => []).add(a);
      }
      final paperRows = groups.entries.map((e) {
        final number = e.key;
        var title = 'Topic drills';
        if (number > 0) {
          title = spec.paper(number)?.title ?? e.value.last.paperTitle;
        }
        return PaperProgress(
          subjectId: spec.id,
          paperNumber: number,
          title: title,
          points: e.value.map(_point).toList(),
        );
      }).toList()
        ..sort((a, b) {
          if (a.paperNumber == 0) return 1;
          if (b.paperNumber == 0) return -1;
          return a.paperNumber.compareTo(b.paperNumber);
        });
      out.add(SubjectProgress(
        subject: spec,
        points: list.map(_point).toList(),
        papers: paperRows,
      ));
    }

    final allPoints = submitted.map(_point).toList();
    final percentages = allPoints.map((p) => p.percentage).toList();
    final overall = percentages.reduce((a, b) => a + b) / percentages.length;
    return ProgressDashboard(
      subjects: out,
      attemptCount: submitted.length,
      overallAverage: overall,
      overallTrend: percentages,
    );
  }
}
