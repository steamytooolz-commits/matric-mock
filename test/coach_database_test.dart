import 'package:flutter_test/flutter_test.dart';
import 'package:matric_mock/data/coach_models.dart';
import 'package:matric_mock/data/database.dart';
import 'package:matric_mock/data/models.dart';
import 'package:matric_mock/services/revision_bank.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

QuestionItem _q(String id, {int marks = 4, String topic = 'Budgets'}) {
  return QuestionItem(
    id: id,
    number: id,
    prompt: 'Question $id',
    marks: marks,
    type: QuestionType.shortAnswer,
    memo: MemoItem(
      answer: 'Model answer $id',
      rubric: const ['1 mark: point one', '1 mark: point two'],
      topic: topic,
    ),
  );
}

TopicResult _result(String attemptId, String topic, double awarded, int total) {
  return TopicResult(
    attemptId: attemptId,
    subjectId: 'english',
    topic: topic,
    awarded: awarded,
    total: total,
    createdAtMs: 1000,
  );
}

RevisionCard _card(
  String id, {
  required int nextReviewAtMs,
  String? sourceAttemptId,
  String? sourceQuestionId,
}) {
  return RevisionCard(
    id: id,
    subjectId: 'english',
    topic: 'Comprehension',
    questionText: 'Question $id',
    modelAnswer: 'Answer $id',
    marks: 3,
    sourceAttemptId: sourceAttemptId,
    sourceQuestionId: sourceQuestionId,
    createdAtMs: 1000,
    nextReviewAtMs: nextReviewAtMs,
  );
}

void main() {
  sqfliteFfiInit();

  late Database raw;
  late AppDatabase db;

  setUp(() async {
    raw = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
    await AppDatabase.createSchema(raw);
    db = AppDatabase.withDatabase(raw);
  });

  tearDown(() async {
    await raw.close();
  });

  group('Topic result queries', () {
    test('saves, replaces and filters topic results per attempt', () async {
      await db.saveTopicResults('a1', [
        _result('a1', 'Comprehension', 3, 5),
        _result('a1', 'Summary', 2, 10),
      ]);
      await db.saveTopicResults('a2', [_result('a2', 'Comprehension', 5, 5)]);

      expect((await db.topicResults()).length, 3);
      expect(await db.hasTopicResultsForAttempt('a1'), isTrue);
      expect(await db.hasTopicResultsForAttempt('missing'), isFalse);
      expect((await db.topicResults(attemptId: 'a2')).single.awarded, 5);
      expect((await db.topicResults(subjectId: 'tourism')), isEmpty);

      // Saving again replaces the rows of that attempt only.
      await db.saveTopicResults('a1', [_result('a1', 'Comprehension', 4, 5)]);
      final a1 = await db.topicResults(attemptId: 'a1');
      expect(a1.length, 1);
      expect(a1.single.topic, 'Comprehension');
      expect(a1.single.awarded, 4);
      expect((await db.topicResults()).length, 2);
    });

    test('deleting an attempt clears its topic results', () async {
      final attempt = ExamAttempt(
        id: 'a1',
        paperId: 'p1',
        subjectId: 'english',
        paperTitle: 'Paper 1',
        paperNumber: 1,
        mode: ExamMode.exam,
        startedAtMs: 1000,
        durationMinutes: 120,
        totalMarks: 70,
        submitted: true,
        submittedAtMs: 2000,
        score: 50,
      );
      await db.saveAttempt(attempt);
      await db.saveTopicResults('a1', [_result('a1', 'Comprehension', 3, 5)]);
      expect((await db.topicResults(attemptId: 'a1')).length, 1);
      await db.deleteAttempt('a1');
      expect(await db.attempt('a1'), isNull);
      expect(await db.topicResults(attemptId: 'a1'), isEmpty);
    });
  });

  group('Revision card queries', () {
    test('orders cards by next review and returns only the cards due today', () async {
      final now = DateTime(2026, 3, 10, 9);
      await db.saveRevisionCard(_card('future',
          nextReviewAtMs: DateTime(2026, 3, 15).millisecondsSinceEpoch));
      await db.saveRevisionCard(_card('today',
          nextReviewAtMs: DateTime(2026, 3, 10, 18).millisecondsSinceEpoch));
      await db.saveRevisionCard(_card('overdue',
          nextReviewAtMs: DateTime(2026, 3, 1).millisecondsSinceEpoch));

      final all = await db.revisionCards();
      expect(all.map((c) => c.id).toList(), ['overdue', 'today', 'future']);
      final due = await db.dueRevisionCards(now: now);
      expect(due.map((c) => c.id).toList(), ['overdue', 'today']);
      expect(await db.dueRevisionCards(now: DateTime(2026, 3, 14, 23)), hasLength(2));
      expect(await db.dueRevisionCards(now: DateTime(2026, 3, 15, 0)), hasLength(3));
    });

    test('finds a card by source, updates its schedule and deletes it', () async {
      await db.saveRevisionCard(_card(
        'c1',
        nextReviewAtMs: DateTime(2026, 3, 11).millisecondsSinceEpoch,
        sourceAttemptId: 'a1',
        sourceQuestionId: 'q2',
      ));
      final found = await db.revisionCardBySource('a1', 'q2');
      expect(found, isNotNull);
      expect(found!.id, 'c1');
      expect(found.topic, 'Comprehension');
      expect(found.marks, 3);
      expect(found.intervalDays, 0);
      expect(found.reviews, 0);
      expect(await db.revisionCardBySource('a1', 'other'), isNull);

      final updated = found.copyWith(
        intervalDays: 3,
        nextReviewAtMs: DateTime(2026, 3, 13).millisecondsSinceEpoch,
        reviews: 1,
        correctCount: 1,
        lastReviewedAtMs: DateTime(2026, 3, 10).millisecondsSinceEpoch,
      );
      await db.saveRevisionCard(updated);
      final reread = await db.revisionCard('c1');
      expect(reread!.intervalDays, 3);
      expect(reread.reviews, 1);
      expect(reread.correctCount, 1);
      expect(reread.lastReviewedAtMs, DateTime(2026, 3, 10).millisecondsSinceEpoch);
      expect(reread.nextReviewAtMs, DateTime(2026, 3, 13).millisecondsSinceEpoch);
      expect((await db.revisionCards()).length, 1);

      await db.deleteRevisionCard('c1');
      expect(await db.revisionCard('c1'), isNull);
      expect(await db.revisionCards(), isEmpty);
    });
  });

  group('Activity log queries', () {
    test('stores timestamps in order and accepts a supplied time', () async {
      final t1 = DateTime(2026, 3, 9, 10).millisecondsSinceEpoch;
      final t2 = DateTime(2026, 3, 10, 11).millisecondsSinceEpoch;
      final t3 = DateTime(2026, 3, 10, 12).millisecondsSinceEpoch;
      await db.logActivity(kind: 'practice', subjectId: 'english', timestampMs: t3);
      await db.logActivity(kind: 'exam', subjectId: 'english', timestampMs: t1);
      await db.logActivity(kind: 'revision', subjectId: 'maths_lit', timestampMs: t2);
      expect(await db.activityTimestamps(), [t1, t2, t3]);
    });
  });

  group('Revision bank sync after marking', () {
    final now = DateTime(2026, 3, 10, 14);

    test('adds wrong and partly wrong questions once, with a 1-day review date', () async {
      final questions = [
        _q('q1', marks: 4),
        _q('q2', marks: 4),
        _q('q3', marks: 2, topic: 'Data handling'),
      ];
      final answers = {
        'q1': const AnswerRecord(awardedMarks: 4),
        'q2': const AnswerRecord(awardedMarks: 2),
        'q3': const AnswerRecord(awardedMarks: 0),
      };
      await RevisionBank.syncAfterMarking(
        db: db,
        attemptId: 'a1',
        subjectId: 'maths_lit',
        questions: questions,
        answers: answers,
        now: now,
      );
      final cards = await db.revisionCards();
      expect(cards.length, 2);
      expect(cards.every((c) => c.reviews == 0), isTrue);
      expect(cards.every((c) => c.intervalDays == 1), isTrue);
      expect(
        cards.every((c) => c.nextReviewAtMs == DateTime(2026, 3, 11).millisecondsSinceEpoch),
        isTrue,
      );
      final q2 = await db.revisionCardBySource('a1', 'q2');
      expect(q2, isNotNull);
      expect(q2!.questionText, 'Question q2');
      expect(q2.modelAnswer, contains('Model answer q2'));
      expect(q2.modelAnswer, contains('Marking points'));
      expect(q2.marks, 4);
      expect(q2.subjectId, 'maths_lit');
      final q3 = await db.revisionCardBySource('a1', 'q3');
      expect(q3!.topic, 'Data handling');

      // A second sync for the same attempt does not duplicate cards.
      await RevisionBank.syncAfterMarking(
        db: db,
        attemptId: 'a1',
        subjectId: 'maths_lit',
        questions: questions,
        answers: answers,
        now: now,
      );
      expect((await db.revisionCards()).length, 2);

      // Nothing is due on the day the cards were created.
      expect(await db.dueRevisionCards(now: now), isEmpty);
      expect(await db.dueRevisionCards(now: DateTime(2026, 3, 11, 7)), hasLength(2));
    });

    test('removes an unreviewed card when the mark becomes full, keeps a reviewed card',
        () async {
      final questions = [
        _q('q1', marks: 4),
        _q('q2', marks: 4),
      ];
      final wrong = {
        'q1': const AnswerRecord(awardedMarks: 1),
        'q2': const AnswerRecord(awardedMarks: 1),
      };
      await RevisionBank.syncAfterMarking(
        db: db,
        attemptId: 'a1',
        subjectId: 'english',
        questions: questions,
        answers: wrong,
        now: now,
      );
      expect((await db.revisionCards()).length, 2);

      // The learner reviewed q2 once; q1 is still untouched.
      final q2Card = (await db.revisionCardBySource('a1', 'q2'))!;
      await db.saveRevisionCard(q2Card.copyWith(reviews: 1, intervalDays: 3));

      final fixed = {
        'q1': const AnswerRecord(awardedMarks: 4, manuallyMarked: true),
        'q2': const AnswerRecord(awardedMarks: 4, manuallyMarked: true),
      };
      await RevisionBank.syncAfterMarking(
        db: db,
        attemptId: 'a1',
        subjectId: 'english',
        questions: questions,
        answers: fixed,
        now: now,
      );
      expect(await db.revisionCardBySource('a1', 'q1'), isNull);
      expect(await db.revisionCardBySource('a1', 'q2'), isNotNull);
    });
  });
}
