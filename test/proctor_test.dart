import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:matric_mock/ai/ai_client.dart';
import 'package:matric_mock/ai/proctor.dart';
import 'package:matric_mock/ai/prompts.dart';
import 'package:matric_mock/ai/thinking.dart';
import 'package:matric_mock/data/caps_data.dart';
import 'package:matric_mock/data/models.dart';
import 'package:matric_mock/data/sample_papers.dart';
import 'package:matric_mock/data/settings.dart';

/// A client that answers every request with one JSON message and records the
/// request bodies so the test can check the full context that was sent.
AiClient jsonClient(String content, List<String> captured) {
  return AiClient(
    baseUrl: 'https://example.test/v1',
    apiKey: '',
    httpClient: MockClient((request) async {
      captured.add(request.body);
      return http.Response(
        jsonEncode({
          'model': 'test-proctor',
          'choices': [
            {
              'message': {'content': content},
              'finish_reason': 'stop',
            }
          ],
          'usage': {'prompt_tokens': 100, 'completion_tokens': 30},
        }),
        200,
        headers: {'content-type': 'application/json'},
      );
    }),
  );
}

ExamAttempt passedAttempt(Paper paper, {String copiedAnswer = ''}) {
  final answers = <String, AnswerRecord>{};
  for (final q in paper.allQuestions) {
    if (q.type == QuestionType.mcq) {
      answers[q.id] = AnswerRecord(
        selectedIndex: q.correctIndex,
        awardedMarks: q.marks.toDouble(),
        feedback: 'Correct.',
      );
    } else {
      answers[q.id] = AnswerRecord(
        text: copiedAnswer.isNotEmpty && q.number == '1.1'
            ? copiedAnswer
            : 'A normal answer for question ${q.number}.',
        awardedMarks: q.marks.toDouble(),
        feedback: 'Good answer.',
      );
    }
  }
  return ExamAttempt(
    id: 'attempt-passed',
    paperId: paper.id,
    subjectId: paper.subjectId,
    paperTitle: paper.title,
    mode: ExamMode.exam,
    startedAtMs: DateTime(2026, 11, 3, 9).millisecondsSinceEpoch,
    durationMinutes: paper.durationMinutes,
    totalMarks: paper.totalMarks,
    answers: answers,
    submitted: true,
    submittedAtMs: DateTime(2026, 11, 3, 10, 30).millisecondsSinceEpoch,
    score: paper.totalMarks * 0.85,
    timeUsedSeconds: 3600,
  )..integrity = IntegrityReport(
      attemptId: 'attempt-passed',
      riskScore: 16,
      rating: 'low',
      summary: '2 integrity events recorded. Risk score 16/100 (Low risk).',
      events: const [],
      autoSubmitted: false,
      generatedAtMs: DateTime(2026, 11, 3, 10, 30).millisecondsSinceEpoch,
      warningsIssued: 0,
    );
}

void main() {
  group('Prompt builder', () {
    test('keywords and CAPS details are in every role prompt', () {
      final subject = CapsData.subjectOrThrow('maths_lit');
      final spec = subject.paper(1)!;

      final setter = ExamPrompts.setterSystemPrompt(subject, spec);
      final reviewer = ExamPrompts.reviewerSystemPrompt(subject, spec);
      final moderator = ExamPrompts.moderatorSystemPrompt(subject, spec);
      final marker = ExamPrompts.markerSystemPrompt(subject, spec);
      for (final prompt in [setter, reviewer, moderator, marker]) {
        expect(prompt, contains('Mathematical Literacy'));
        expect(prompt, contains('Paper number: Paper 1'));
        expect(prompt, contains('Duration: 180 minutes'));
        expect(prompt, contains('Total marks: 150'));
        expect(prompt, contains('Question 1: Short contexts (Level 1)'));
        expect(prompt, contains('Question 2: Finance contexts'));
        expect(prompt, contains('Loans and investments'));
        expect(prompt, contains('Knowledge'));
        expect(prompt, contains('Routine procedures'));
        expect(prompt, contains('Complex procedures'));
        expect(prompt, contains('Problem solving'));
        expect(prompt, contains('MARK ALLOCATION RULES'));
        expect(prompt, contains('MARKING GUIDELINE (MEMO) RULES'));
        expect(prompt, contains('JSON OUTPUT RULES'));
        expect(prompt, contains('National Senior Certificate'));
        expect(prompt, contains('DBE'));
      }
    });

    test('moderator prompt carries the full question and memo text', () {
      final paper = englishPaper1();
      final spec = CapsData.subjectOrThrow('english').paper(1)!;
      final prompt = ExamPrompts.moderatorUserPrompt(paper, spec);
      final first = paper.allQuestions.first;
      expect(prompt, contains(first.prompt));
      expect(prompt, contains(first.memo.answer));
      expect(prompt, contains(first.memo.rubric.first));
      expect(prompt, contains(paper.sections.first.instructions));
      expect(prompt, contains(paper.encode()));
    });

    test('proctor prompt lists every cheat signal and the strictness rules', () {
      final subject = CapsData.subjectOrThrow('english');
      final spec = subject.paper(1)!;
      final lenient = ExamPrompts.proctorSystemPrompt(
          subject: subject, spec: spec, strictness: ProctorAiStrictness.lenient);
      final normal = ExamPrompts.proctorSystemPrompt(
          subject: subject, spec: spec, strictness: ProctorAiStrictness.normal);
      final strict = ExamPrompts.proctorSystemPrompt(
          subject: subject, spec: spec, strictness: ProctorAiStrictness.strict);
      expect(normal, contains('Answers copied from another source'));
      expect(normal, contains('Two answers that match another student'));
      expect(normal, contains('pattern of app switches'));
      expect(normal, contains('typed far faster'));
      expect(normal, contains('Sudden score jumps'));
      expect(normal, contains('Using notes or another device'));
      expect(normal, contains('left and resumed'));
      expect(normal, contains('JSON OUTPUT RULES'));
      expect(normal, contains('Paper number: Paper 1'));
      expect(normal, contains('Duration: 120 minutes'));
      expect(normal, contains('Total marks: 70'));
      expect(normal, contains('Comprehension'));
      expect(lenient, contains('LENIENT'));
      expect(normal, contains('NORMAL'));
      expect(strict, contains('STRICT'));
      expect(strict, contains('any credible cheating signal'));
      expect(lenient, contains('strong, clear evidence'));
    });

    test('proctor user prompt carries the full session log, answers and paper', () {
      final paper = englishPaper1();
      final attempt = passedAttempt(paper, copiedAnswer: 'This answer was copied from a website.');
      final events = [
        ProctorEvent(
          attemptId: attempt.id,
          timestampMs: DateTime(2026, 11, 3, 9, 12, 5).millisecondsSinceEpoch,
          type: 'paste',
          severity: 'high',
          detail: 'Text was pasted into an answer field (38 characters).',
          riskDelta: 10,
        ),
        ProctorEvent(
          attemptId: attempt.id,
          timestampMs: DateTime(2026, 11, 3, 9, 14, 22).millisecondsSinceEpoch,
          type: 'appSwitch',
          severity: 'medium',
          detail: 'Another app came to the foreground.',
          riskDelta: 6,
        ),
      ];
      final prompt = ExamPrompts.proctorUserPrompt(
        paper: paper,
        attempt: attempt,
        events: events,
        otherAttempts: [attempt],
        strictness: ProctorAiStrictness.normal,
      );
      expect(prompt, contains('Text was pasted into an answer field (38 characters).'));
      expect(prompt, contains('Another app came to the foreground.'));
      expect(prompt, contains('This answer was copied from a website.'));
      expect(prompt, contains(paper.allQuestions.first.prompt));
      expect(prompt, contains(paper.allQuestions.first.memo.answer));
      expect(prompt, contains('TIMING AND ANSWER FACTS'));
      expect(prompt, contains('characters per minute'));
      expect(prompt, contains('Strictness: normal'));
    });
  });

  group('Proctor AI', () {
    test('fails a student who passed when cheating signs are found', () async {
      final paper = englishPaper1();
      final attempt = passedAttempt(
        paper,
        copiedAnswer: 'This answer was copied from another student exactly, word for word.',
      );
      expect(attempt.percentage, greaterThan(50));
      expect(attempt.failedByProctor, isFalse);

      final captured = <String>[];
      final client = jsonClient(
        jsonEncode({
          'passed': false,
          'verdict': 'FAIL',
          'summary': 'The learner pasted an answer and switched apps while answering.',
          'findings': [
            {
              'category': 'Copied answers',
              'reason': 'Answer 1.1 matches another session exactly.',
              'time': '2026-11-03 09:12:05',
              'evidence': 'Paste event at 09:12:05 and identical answer text in session B.',
            },
            {
              'category': 'App switches',
              'reason': 'A pattern of app switches while answering.',
              'time': '2026-11-03 09:14:22',
              'evidence': 'App switched away 4 times while Question 1 was open.',
            },
          ],
        }),
        captured,
      );
      final settings = AppSettings(
        baseUrl: 'https://example.test/v1',
        proctorModel: 'test-proctor',
        aiMasterEnabled: true,
      );
      final events = [
        ProctorEvent(
          attemptId: attempt.id,
          timestampMs: DateTime(2026, 11, 3, 9, 12, 5).millisecondsSinceEpoch,
          type: 'paste',
          severity: 'high',
          detail: 'Text was pasted into an answer field (70 characters).',
          riskDelta: 10,
        ),
      ];
      final tracker = ThinkingTracker(
        kind: 'proctor',
        subjectId: paper.subjectId,
        subjectName: 'English Home Language',
        paperNumber: paper.paperNumber,
        paperTitle: paper.title,
        model: 'test-proctor',
        budgetMinutes: 23,
      );

      final outcome = await ProctorService(client, settings).evaluate(
        attempt: attempt,
        paper: paper,
        events: events,
        tracker: tracker,
      );

      expect(outcome.failed, isTrue);
      expect(outcome.attempt.failedByProctor, isTrue);
      expect(outcome.finalOutcomeLabel, 'FAILED BY AI PROCTOR');
      expect(outcome.report.findings.length, 2);
      expect(outcome.report.reasonLine, contains('Answer 1.1 matches another session exactly.'));
      expect(outcome.report.reasonLine, contains('2026-11-03 09:12:05'));
      expect(outcome.report.reasonLine, contains('Paste event at 09:12:05'));
      expect(tracker.checks.any((c) => c.name == 'AI proctor' && !c.passed), isTrue);

      // The full session log and the full answer text went to the model.
      expect(captured, isNotEmpty);
      final sent = captured.first;
      expect(sent, contains('Text was pasted into an answer field (70 characters).'));
      expect(sent, contains('This answer was copied from another student exactly'));
      expect(sent, contains(paper.allQuestions.first.memo.answer));
      expect(sent, contains('85.0%'));
      expect(sent, contains('Strictness: normal'));
    });

    test('a clean session stays passed', () async {
      final paper = englishPaper1();
      final attempt = passedAttempt(paper);

      final captured = <String>[];
      final client = jsonClient(
        jsonEncode({
          'passed': true,
          'verdict': 'PASS',
          'summary': 'No cheating signs were found in the session log or answers.',
          'findings': [],
        }),
        captured,
      );
      final settings = AppSettings(
        baseUrl: 'https://example.test/v1',
        proctorModel: 'test-proctor',
        aiMasterEnabled: true,
      );

      final outcome = await ProctorService(client, settings).evaluate(
        attempt: attempt,
        paper: paper,
        events: const [],
      );

      expect(outcome.failed, isFalse);
      expect(outcome.report.passed, isTrue);
      expect(outcome.report.findings, isEmpty);
      expect(outcome.attempt.failedByProctor, isFalse);
      expect(outcome.finalOutcomeLabel, 'Passed');

      final decoded = ExamAttempt.decode(outcome.attempt.encode());
      expect(decoded.proctor, isNotNull);
      expect(decoded.failedByProctor, isFalse);
    });

    test('a proctor fail cannot be overridden by the score or a later pass', () async {
      final paper = englishPaper1();
      final attempt = passedAttempt(paper);
      final failReport = ProctorReport(
        passed: false,
        summary: 'Answer copied from another source.',
        findings: const [
          ProctorFinding(
            category: 'Copied answers',
            reason: 'Answer 1.1 is copied word for word from another source.',
            time: '2026-11-03 09:20:00',
            evidence: 'Paste event and matching text.',
          )
        ],
        model: 'test-proctor',
        strictness: ProctorAiStrictness.normal,
        checkedAtMs: 1,
      );
      attempt.proctor = failReport;
      attempt.score = paper.totalMarks.toDouble();

      expect(attempt.failedByProctor, isTrue);
      expect(attempt.finalOutcomeLabel, 'FAILED BY AI PROCTOR');
      final decoded = ExamAttempt.decode(attempt.encode());
      expect(decoded.percentage, 100);
      expect(decoded.failedByProctor, isTrue);
      expect(decoded.proctor!.reasonLine, contains('copied word for word'));

      // Even a later PASS from the model cannot clear an existing fail.
      final client = jsonClient(
        jsonEncode({
          'passed': true,
          'verdict': 'PASS',
          'summary': 'No cheating signs.',
          'findings': [],
        }),
        <String>[],
      );
      final settings = AppSettings(
        baseUrl: 'https://example.test/v1',
        proctorModel: 'test-proctor',
        aiMasterEnabled: true,
      );
      final outcome = await ProctorService(client, settings).evaluate(
        attempt: attempt,
        paper: paper,
        events: const [],
      );
      expect(outcome.attempt.failedByProctor, isTrue);
      expect(outcome.attempt.proctor!.reasonLine, contains('copied word for word'));
    });

    test('settings store the proctor switch and strictness', () {
      final settings = AppSettings();
      expect(settings.proctoring.aiProctorEnabled, isTrue);
      expect(settings.proctoring.aiProctorStrictness, ProctorAiStrictness.normal);
      settings.proctoring.aiProctorEnabled = false;
      settings.proctoring.aiProctorStrictness = ProctorAiStrictness.strict;

      final decoded = AppSettings.fromJson(settings.toJson());
      expect(decoded.proctoring.aiProctorEnabled, isFalse);
      expect(decoded.proctoring.aiProctorStrictness, ProctorAiStrictness.strict);
      expect(decoded.proctorModel, settings.proctorModel);
    });
  });
}
