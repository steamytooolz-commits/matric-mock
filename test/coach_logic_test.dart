import 'package:flutter_test/flutter_test.dart';
import 'package:matric_mock/data/caps_data.dart';
import 'package:matric_mock/data/coach_models.dart';
import 'package:matric_mock/data/models.dart';
import 'package:matric_mock/data/paper_validator.dart';
import 'package:matric_mock/data/sample_papers.dart';
import 'package:matric_mock/data/settings.dart';
import 'package:matric_mock/services/pdf_service.dart';
import 'package:matric_mock/services/progress_analytics.dart';
import 'package:matric_mock/services/revision_bank.dart';
import 'package:matric_mock/services/spaced_repetition.dart';
import 'package:matric_mock/services/study_streak.dart';
import 'package:matric_mock/services/topic_practice_builder.dart';
import 'package:matric_mock/services/topic_scoring.dart';

QuestionItem _q(
  String id, {
  int marks = 4,
  String topic = 'Comprehension',
  String prompt = 'Question text',
  QuestionType type = QuestionType.shortAnswer,
}) {
  return QuestionItem(
    id: id,
    number: id,
    prompt: prompt,
    marks: marks,
    type: type,
    memo: MemoItem(
      answer: 'Model answer for $id',
      rubric: const ['1 mark: point'],
      topic: topic,
    ),
  );
}

ExamAttempt _attempt({
  required String id,
  String subjectId = 'english',
  int paperNumber = 1,
  ExamMode mode = ExamMode.exam,
  required int submittedAtMs,
  required double score,
  required int totalMarks,
  String? paperTitle,
  String? paperId,
}) {
  return ExamAttempt(
    id: id,
    paperId: paperId ?? (paperNumber == 0 ? 'practice' : 'sample-$subjectId-p$paperNumber'),
    subjectId: subjectId,
    paperTitle: paperTitle ?? 'Test ${subjectId.toUpperCase()} P$paperNumber',
    paperNumber: paperNumber,
    mode: mode,
    startedAtMs: submittedAtMs - 60000,
    durationMinutes: 120,
    totalMarks: totalMarks,
    submitted: true,
    submittedAtMs: submittedAtMs,
    score: score,
    timeUsedSeconds: 3600,
  );
}

TopicResult _topicResult(
  String attemptId,
  String subjectId,
  String topic,
  double awarded,
  int total,
) {
  return TopicResult(
    attemptId: attemptId,
    subjectId: subjectId,
    topic: topic,
    awarded: awarded,
    total: total,
    createdAtMs: 1000,
  );
}

void main() {
  group('Topic scoring', () {
    test('groups marks per topic and counts skipped questions as zero', () {
      final questions = [
        _q('q1', marks: 2, topic: 'Comprehension'),
        _q('q2', marks: 3, topic: 'Comprehension'),
        _q('q3', marks: 5, topic: 'Language structures'),
        _q('q4', marks: 4, topic: ''),
      ];
      final answers = {
        'q1': const AnswerRecord(awardedMarks: 2),
        'q2': const AnswerRecord(awardedMarks: 1),
        'q4': const AnswerRecord(awardedMarks: 2),
      };
      final results = TopicScoring.resultsForQuestions(
        attemptId: 'a1',
        subjectId: 'english',
        questions: questions,
        answers: answers,
        createdAtMs: 5000,
      );
      expect(results.length, 3);
      final comp = results.firstWhere((r) => r.topic == 'Comprehension');
      expect(comp.awarded, 3);
      expect(comp.total, 5);
      expect(comp.percentage, closeTo(60, 0.001));
      final lang = results.firstWhere((r) => r.topic == 'Language structures');
      expect(lang.awarded, 0); // skipped question counts 0
      expect(lang.total, 5);
      expect(lang.percentage, 0);
      final general = results.firstWhere((r) => r.topic == 'General');
      expect(general.awarded, 2);
      expect(general.total, 4);
      expect(general.createdAtMs, 5000);
    });

    test('wrongQuestions returns wrong, partly wrong and skipped questions', () {
      final questions = [
        _q('q1', marks: 4),
        _q('q2', marks: 4),
        _q('q3', marks: 4),
        _q('q4', marks: 4),
      ];
      final answers = {
        'q1': const AnswerRecord(awardedMarks: 4),
        'q2': const AnswerRecord(awardedMarks: 2),
        'q3': const AnswerRecord(awardedMarks: 0),
      };
      final wrong = TopicScoring.wrongQuestions(questions: questions, answers: answers);
      expect(wrong.map((q) => q.id).toList(), ['q2', 'q3', 'q4']);
    });

    test('aggregate sorts the weakest topic first and weights by marks', () {
      final results = [
        _topicResult('a1', 'maths_lit', 'Data handling', 8, 10),
        _topicResult('a1', 'maths_lit', 'Budgets', 2, 10),
        _topicResult('a2', 'maths_lit', 'Budgets', 4, 10),
        _topicResult('a1', 'tourism', 'Attractions', 1, 10),
        _topicResult('a2', 'maths_lit', 'Data handling', 10, 10),
      ];
      final all = TopicScoring.aggregate(results);
      expect(all.first.topic, 'Attractions');
      final budgets = all.firstWhere((r) => r.topic == 'Budgets');
      expect(budgets.attempts, 2);
      expect(budgets.awarded, 6);
      expect(budgets.total, 20);
      expect(budgets.percentage, closeTo(30, 0.001));
      final data = all.firstWhere((r) => r.topic == 'Data handling');
      expect(data.attempts, 2);
      expect(data.percentage, closeTo(90, 0.001));
      // Same attempt id on two topics counts as two attempts for different topics.
      final maths = TopicScoring.aggregate(results, subjectId: 'maths_lit');
      expect(maths.every((r) => r.subjectId == 'maths_lit'), isTrue);
      expect(maths.length, 2);
    });
  });

  group('Spaced repetition', () {
    test('intervals move through 1, 3, 7 and 14 days and reset on a wrong answer', () {
      expect(SpacedRepetition.intervals, [1, 3, 7, 14]);
      expect(SpacedRepetition.nextIntervalDays(currentIntervalDays: 0, correct: true), 1);
      expect(SpacedRepetition.nextIntervalDays(currentIntervalDays: 1, correct: true), 3);
      expect(SpacedRepetition.nextIntervalDays(currentIntervalDays: 3, correct: true), 7);
      expect(SpacedRepetition.nextIntervalDays(currentIntervalDays: 7, correct: true), 14);
      expect(SpacedRepetition.nextIntervalDays(currentIntervalDays: 14, correct: true), 14);
      expect(SpacedRepetition.nextIntervalDays(currentIntervalDays: 7, correct: false), 1);
      expect(SpacedRepetition.nextIntervalDays(currentIntervalDays: 0, correct: false), 1);
    });

    test('next review date lands on the right calendar day', () {
      final now = DateTime(2026, 3, 10, 15, 30);
      expect(
        SpacedRepetition.nextReviewDate(now, currentIntervalDays: 0, correct: false),
        DateTime(2026, 3, 11),
      );
      expect(
        SpacedRepetition.nextReviewDate(now, currentIntervalDays: 1, correct: true),
        DateTime(2026, 3, 13),
      );
      expect(
        SpacedRepetition.nextReviewDate(now, currentIntervalDays: 7, correct: true),
        DateTime(2026, 3, 24),
      );
      expect(
        SpacedRepetition.nextReviewAtMs(now, currentIntervalDays: 3, correct: false),
        DateTime(2026, 3, 11).millisecondsSinceEpoch,
      );
    });

    test('half the marks or more counts as correct', () {
      expect(SpacedRepetition.isCorrect(2, 4), isTrue);
      expect(SpacedRepetition.isCorrect(2.5, 4), isTrue);
      expect(SpacedRepetition.isCorrect(1.5, 4), isFalse);
      expect(SpacedRepetition.isCorrect(0, 3), isFalse);
      expect(SpacedRepetition.isCorrect(1, 0), isTrue);
    });

    test('due check and days until review', () {
      final now = DateTime(2026, 3, 10, 8);
      RevisionCard card(int nextMs) => RevisionCard(
            id: 'c',
            subjectId: 'english',
            topic: 'Summary',
            questionText: 'Q',
            modelAnswer: 'A',
            marks: 3,
            createdAtMs: 0,
            nextReviewAtMs: nextMs,
          );
      final dueToday = card(DateTime(2026, 3, 10, 23).millisecondsSinceEpoch);
      final overdue = card(DateTime(2026, 3, 8).millisecondsSinceEpoch);
      final tomorrow = card(DateTime(2026, 3, 11, 0, 1).millisecondsSinceEpoch);
      expect(SpacedRepetition.isDue(dueToday, now), isTrue);
      expect(SpacedRepetition.isDue(overdue, now), isTrue);
      expect(SpacedRepetition.isDue(tomorrow, now), isFalse);
      expect(SpacedRepetition.daysUntilReview(tomorrow, now), 1);
      expect(SpacedRepetition.daysUntilReview(dueToday, now), 0);
      expect(SpacedRepetition.daysUntilReview(overdue, now), -2);
    });

    test('model answer keeps the memo tick list', () {
      final q = _q('q1');
      final text = RevisionBank.modelAnswerFor(q);
      expect(text, contains('Model answer for q1'));
      expect(text, contains('1 mark: point'));
    });
  });

  group('Study streak', () {
    int ms(DateTime d) => d.millisecondsSinceEpoch;
    final now = DateTime(2026, 3, 15, 12);

    test('counts consecutive days ending today', () {
      final stamps = [
        ms(DateTime(2026, 3, 13, 9)),
        ms(DateTime(2026, 3, 14, 20)),
        ms(DateTime(2026, 3, 15, 7)),
      ];
      expect(StudyStreak.currentStreak(stamps, now: now), 3);
    });

    test('keeps the streak alive when today has no activity yet', () {
      final stamps = [
        ms(DateTime(2026, 3, 13, 9)),
        ms(DateTime(2026, 3, 14, 20)),
      ];
      expect(StudyStreak.currentStreak(stamps, now: now), 2);
    });

    test('a missed day breaks the streak', () {
      final stamps = [
        ms(DateTime(2026, 3, 12, 9)),
        ms(DateTime(2026, 3, 15, 9)),
      ];
      expect(StudyStreak.currentStreak(stamps, now: now), 1);
      expect(
        StudyStreak.currentStreak([ms(DateTime(2026, 3, 12, 9))], now: now),
        0,
      );
      expect(StudyStreak.currentStreak(const [], now: now), 0);
    });

    test('several activities on the same day count as one streak day', () {
      final stamps = [
        ms(DateTime(2026, 3, 14, 8)),
        ms(DateTime(2026, 3, 14, 12)),
        ms(DateTime(2026, 3, 15, 8)),
      ];
      expect(StudyStreak.currentStreak(stamps, now: now), 2);
    });

    test('daily goal counts every activity on the day', () {
      final stamps = [
        ms(DateTime(2026, 3, 15, 8)),
        ms(DateTime(2026, 3, 15, 9)),
        ms(DateTime(2026, 3, 15, 21)),
        ms(DateTime(2026, 3, 14, 9)),
      ];
      expect(StudyStreak.countOn(stamps, DateTime(2026, 3, 15)), 3);
      expect(StudyStreak.countOn(stamps, DateTime(2026, 3, 14)), 1);
      expect(StudyStreak.countOn(stamps, DateTime(2026, 3, 13)), 0);
      expect(StudyStreak.longestStreak(stamps), 2);
    });
  });

  group('Progress analytics', () {
    final t1 = DateTime(2026, 2, 1, 10).millisecondsSinceEpoch;
    final t2 = DateTime(2026, 2, 5, 10).millisecondsSinceEpoch;
    final t3 = DateTime(2026, 2, 8, 10).millisecondsSinceEpoch;
    final t4 = DateTime(2026, 2, 9, 10).millisecondsSinceEpoch;

    test('empty history gives the empty dashboard', () {
      final dash = ProgressAnalytics.build(attempts: const []);
      expect(dash.isEmpty, isTrue);
      expect(dash.attemptCount, 0);
      expect(dash.overallAverage, isNull);
      expect(dash.subjects, isEmpty);
      expect(dash.overallTrend, isEmpty);
    });

    test('groups by subject and paper with latest, best, average and trend', () {
      final attempts = [
        _attempt(id: 'a2', submittedAtMs: t2, score: 56, totalMarks: 70),
        _attempt(id: 'a1', submittedAtMs: t1, score: 40, totalMarks: 70),
        _attempt(
          id: 'a3',
          submittedAtMs: t3,
          score: 10,
          totalMarks: 20,
          mode: ExamMode.practice,
        ),
        _attempt(
          id: 'm1',
          subjectId: 'maths_lit',
          submittedAtMs: t4,
          score: 75,
          totalMarks: 150,
        ),
      ];
      final dash = ProgressAnalytics.build(attempts: attempts);
      expect(dash.isEmpty, isFalse);
      expect(dash.attemptCount, 4);
      expect(dash.subjects.length, 2);
      final english = dash.subjects.firstWhere((s) => s.subject.id == 'english');
      expect(english.attempts, 3);
      expect(english.papers.length, 2);
      final paper1 = english.papers.firstWhere((p) => p.paperNumber == 1);
      expect(paper1.attempts, 2);
      expect(paper1.latestMark, closeTo(80, 0.001));
      expect(paper1.bestMark, closeTo(80, 0.001));
      expect(paper1.averagePercentage, closeTo((40 / 70 * 100 + 80) / 2, 0.001));
      expect(paper1.trend.length, 2);
      expect(paper1.trend.first, closeTo(40 / 70 * 100, 0.001));
      expect(paper1.trend.last, closeTo(80, 0.001));
      final drills = english.papers.firstWhere((p) => p.paperNumber == 0);
      expect(drills.label, 'Practice drills');
      expect(drills.attempts, 1);
      expect(drills.latestMark, closeTo(50, 0.001));
      expect(english.trend.length, 3);
      expect(english.latestMark, closeTo(50, 0.001));
      final overall =
          ((40 / 70 * 100) + 80 + 50 + 50) / 4;
      expect(dash.overallAverage, closeTo(overall, 0.001));
      expect(dash.overallTrend.length, 4);
      // In-progress attempts are ignored.
      final draft = _attempt(id: 'x', submittedAtMs: t4, score: 0, totalMarks: 70)
        ..submitted = false;
      expect(ProgressAnalytics.build(attempts: [draft]).isEmpty, isTrue);
    });

    test('paper number falls back to the stored paper when the attempt has none', () {
      final old = _attempt(
        id: 'old',
        paperNumber: 0,
        submittedAtMs: t1,
        score: 42,
        totalMarks: 70,
        paperId: 'legacy-paper',
      );
      final paper = buildSamplePapers().firstWhere((p) => p.subjectId == 'english');
      final dash = ProgressAnalytics.build(
        attempts: [old],
        papersById: {old.paperId: paper},
      );
      expect(dash.subjects.single.papers.single.paperNumber, paper.paperNumber);
    });
  });

  group('Practice paper from sample topics (no AI)', () {
    test('builds an on-topic short paper that passes the practice validator', () {
      final subject = CapsData.subjectOrThrow('english');
      final spec = subject.paper(1)!;
      final paper = TopicPracticeBuilder.buildFromSamples(
        subject: subject,
        spec: spec,
        topics: const ['Comprehension'],
      );
      expect(paper, isNotNull);
      expect(paper!.allQuestions, isNotEmpty);
      expect(paper.allQuestions.every((q) => q.memo.topic == 'Comprehension'), isTrue);
      expect(paper.computedMarks, paper.totalMarks);
      expect(paper.totalMarks, greaterThan(0));
      final result = PaperValidator.validatePractice(
        paper,
        spec,
        onlyTopics: const ['Comprehension'],
      );
      expect(result.errors, isEmpty, reason: result.errors.join('; '));
      // The normal validator still requires the full official mark total.
      expect(PaperValidator.validate(paper, spec).isValid, isFalse);
    });

    test('works for another subject and returns null for unknown topics', () {
      final subject = CapsData.subjectOrThrow('maths_lit');
      final spec = subject.paper(1)!;
      final paper = TopicPracticeBuilder.buildFromSamples(
        subject: subject,
        spec: spec,
        topics: const ['Financial documents'],
      );
      expect(paper, isNotNull);
      expect(
        paper!.allQuestions.every((q) => q.memo.topic == 'Financial documents'),
        isTrue,
      );
      expect(
        TopicPracticeBuilder.buildFromSamples(
          subject: subject,
          spec: spec,
          topics: const ['No such topic'],
        ),
        isNull,
      );
    });

    test('picks the English paper for each topic group', () {
      final english = CapsData.subjectOrThrow('english');
      expect(TopicPracticeBuilder.paperNumberForTopic(english, 'Comprehension'), 1);
      expect(TopicPracticeBuilder.paperNumberForTopic(english, 'Poetry'), 2);
      expect(TopicPracticeBuilder.paperNumberForTopic(english, 'Essay writing'), 3);
      final tourism = CapsData.subjectOrThrow('tourism');
      expect(TopicPracticeBuilder.paperNumberForTopic(tourism, 'Attractions'), 1);
    });

    test('validator practice mode enforces the chosen topics and format rules', () {
      final subject = CapsData.subjectOrThrow('english');
      final spec = subject.paper(1)!;
      final paper = TopicPracticeBuilder.buildFromSamples(
        subject: subject,
        spec: spec,
        topics: const ['Comprehension'],
      )!;
      final offTopic = PaperValidator.validatePractice(
        paper,
        spec,
        onlyTopics: const ['Summary'],
      );
      expect(offTopic.isValid, isFalse);
      expect(offTopic.errors.join(' '), contains('not one of the chosen topics'));
    });
  });

  group('CSV export text', () {
    test('attempt history CSV has a header, a row and escapes commas and quotes', () {
      final attempt = _attempt(
        id: 'a1',
        submittedAtMs: DateTime(2026, 2, 5, 10).millisecondsSinceEpoch,
        score: 56,
        totalMarks: 70,
        paperTitle: 'Paper 1, "Language" in Context',
      );
      final csv = PdfService.attemptHistoryCsvText([attempt]);
      final lines = csv.trim().split('\n');
      expect(lines.length, 2);
      expect(lines.first, startsWith('Date,Subject,Paper,Paper title,Mode'));
      expect(lines[1], contains('"Paper 1, ""Language"" in Context"'));
      expect(lines[1], contains('English Home Language,Paper 1,'));
      expect(lines[1], contains('80.0,7,Completed'));
    });

    test('revision bank CSV escapes new lines and includes the review dates', () {
      final card = RevisionCard(
        id: 'rev-1',
        subjectId: 'tourism',
        topic: 'Attractions',
        questionText: 'Name two attractions, and explain.',
        modelAnswer: 'Line one\nLine two',
        marks: 4,
        createdAtMs: DateTime(2026, 3, 1).millisecondsSinceEpoch,
        nextReviewAtMs: DateTime(2026, 3, 4).millisecondsSinceEpoch,
        intervalDays: 3,
        reviews: 2,
        correctCount: 1,
      );
      final csv = PdfService.revisionBankCsvText([card]);
      expect(csv, contains('"Line one\nLine two"'));
      expect(csv, contains('"Name two attractions, and explain."'));
      expect(csv, contains('2026-03-01'));
      expect(csv, contains('2026-03-04'));
      expect(csv, contains(',Tourism,Attractions,'));
    });
  });

  group('Daily goal setting', () {
    test('defaults to 3, copies, clamps and round-trips through JSON', () {
      final defaults = AppSettings();
      expect(defaults.dailyGoal, 3);
      final next = defaults.copy()..dailyGoal = 6;
      expect(next.dailyGoal, 6);
      expect(defaults.dailyGoal, 3);
      expect(AppSettings.fromJson(next.toJson()).dailyGoal, 6);
      expect(AppSettings.fromJson({'dailyGoal': 99}).dailyGoal, 12);
      expect(AppSettings.fromJson({'dailyGoal': 0}).dailyGoal, 1);
      expect(AppSettings.fromJson(const {}).dailyGoal, 3);
    });
  });
}
