import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:matric_mock/ai/ai_client.dart';
import 'package:matric_mock/ai/exam_setter.dart';
import 'package:matric_mock/ai/reviewer.dart';
import 'package:matric_mock/ai/thinking.dart';
import 'package:matric_mock/data/caps_data.dart';
import 'package:matric_mock/data/settings.dart';
import 'package:matric_mock/data/paper_validator.dart';
import 'package:matric_mock/data/sample_papers.dart';

/// SSE body that streams [chunks] as content deltas.
Stream<List<int>> sseStream(List<String> chunks, {void Function()? afterEach}) async* {
  for (final chunk in chunks) {
    final payload = jsonEncode({
      'choices': [
        {
          'delta': {'content': chunk},
        }
      ],
    });
    yield utf8.encode('data: $payload\n\n');
    await Future<void>.delayed(const Duration(milliseconds: 1));
    afterEach?.call();
  }
  yield utf8.encode('data: [DONE]\n\n');
}

MockClient streamingClient(List<String> chunks, {void Function()? afterEach}) {
  return MockClient.streaming((request, bodyStream) async {
    return http.StreamedResponse(
      sseStream(chunks, afterEach: afterEach),
      200,
      headers: {'content-type': 'text/event-stream'},
    );
  });
}

void main() {
  group('AiBudget', () {
    final start = DateTime(2026, 1, 1, 9);

    test('counts down to the deadline', () {
      final budget = AiBudget(startedAt: start, minutes: 15);
      expect(budget.remainingSecondsAt(start), 900);
      expect(budget.remainingSecondsAt(start.add(const Duration(minutes: 5))), 600);
      expect(budget.expiredAt(start.add(const Duration(minutes: 14, seconds: 59))), isFalse);
    });

    test('expires exactly at the deadline and never goes negative', () {
      final budget = AiBudget(startedAt: start, minutes: 15);
      expect(budget.expiredAt(start.add(const Duration(minutes: 15))), isTrue);
      expect(budget.remainingSecondsAt(start.add(const Duration(minutes: 20))), 0);
      expect(budget.progressAt(start.add(const Duration(minutes: 30))), 1);
    });

    test('progress runs from 0 to 1', () {
      final budget = AiBudget(startedAt: start, minutes: 10);
      expect(budget.progressAt(start), 0);
      expect(budget.progressAt(start.add(const Duration(minutes: 5))), closeTo(0.5, 0.001));
    });
  });

  group('ThinkingTracker stages', () {
    late DateTime now;
    ThinkingTracker tracker() => ThinkingTracker(
          kind: 'generate',
          subjectId: 'english',
          subjectName: 'English Home Language',
          paperNumber: 1,
          paperTitle: 'English Paper 1',
          model: 'test-model',
          budgetMinutes: 15,
          clock: () => now,
        );

    setUp(() => now = DateTime(2026, 1, 1, 9));

    test('records each stage with a start and an end time', () {
      final t = tracker();
      expect(t.currentStage, GenStage.queued);

      t.setStage(GenStage.planning, note: 'Reading CAPS');
      now = now.add(const Duration(minutes: 1));
      t.setStage(GenStage.writing);
      now = now.add(const Duration(minutes: 3));
      t.setStage(GenStage.checkingMarks);

      expect(t.stages.length, 4);
      expect(t.stages.map((s) => s.stage),
          [GenStage.queued, GenStage.planning, GenStage.writing, GenStage.checkingMarks]);
      expect(t.stages[0].endedAtMs, isNotNull);
      expect(t.stages[1].note, 'Reading CAPS');
      expect(t.currentStage, GenStage.checkingMarks);
      expect(t.stages.last.endedAtMs, isNull);
    });

    test('does not add a duplicate span for the same stage', () {
      final t = tracker();
      t.setStage(GenStage.writing);
      t.setStage(GenStage.writing, note: 'Still writing');
      expect(t.stages.where((s) => s.stage == GenStage.writing).length, 1);
      expect(t.stages.last.note, 'Still writing');
    });

    test('tracks the time budget and stops at the deadline', () {
      final t = tracker();
      expect(t.remainingSeconds, 900);
      now = now.add(const Duration(minutes: 10));
      expect(t.remainingSeconds, 300);
      expect(t.expired, isFalse);
      now = now.add(const Duration(minutes: 6));
      expect(t.expired, isTrue);
      expect(t.remainingSeconds, 0);
    });

    test('adds tokens, requests, retries and repair notes', () {
      final t = tracker();
      t.addUsage(prompt: 100, completion: 250);
      t.addUsage(prompt: 20, completion: 30);
      t.countRequest();
      t.countRequest();
      t.noteRetry('timeout');
      t.countAttempt();
      t.noteRepair('Fixed mark total');

      expect(t.totalTokens, 400);
      expect(t.requests, 2);
      expect(t.retries, 1);
      expect(t.attempts, 2);
      expect(t.repairs.first, contains('timeout'));
    });

    test('keeps the last part of a very long stream', () {
      final t = ThinkingTracker(
        kind: 'generate',
        subjectId: 'english',
        subjectName: 'English',
        paperNumber: 1,
        paperTitle: 'Paper',
        model: 'm',
        budgetMinutes: 15,
        clock: () => now,
        stageTextLimit: 50,
      );
      t.pushText('a' * 60);
      t.pushText('b' * 20);
      expect(t.excerpt.length, 50);
      expect(t.excerpt.endsWith('b'), isTrue);
    });

    test('records reasoning only when the provider sends it', () {
      final t = tracker();
      t.pushText('{"sections":[]}');
      expect(t.reasoningFromProvider, isFalse);
      expect(t.reasoningSummary, isEmpty);

      t.pushReasoning('Plan the paper in three sections.');
      expect(t.reasoningFromProvider, isTrue);
      expect(t.reasoningSummary, contains('three sections'));
    });

    test('finish marks the run done and freezes the log', () {
      final t = tracker();
      now = now.add(const Duration(minutes: 2));
      t.setStage(GenStage.writing);
      t.addUsage(prompt: 10, completion: 20);
      t.finish(
        status: GenerationStatus.complete,
        summary: 'Paper done',
        paperId: 'paper-1',
        approved: true,
        moderationScore: 82,
      );
      expect(t.finished, isTrue);
      final log = t.toLog();
      expect(log.status, GenerationStatus.complete);
      expect(log.paperId, 'paper-1');
      expect(log.totalTokens, 30);
      expect(log.approved, isTrue);
      expect(log.moderationScore, 82);
      expect(log.stages.last.endedAtMs, isNotNull);
    });
  });

  group('GenerationLog', () {
    test('round-trips through JSON', () {
      final log = GenerationLog(
        id: 'log-1',
        kind: 'generate',
        subjectId: 'tourism',
        subjectName: 'Tourism',
        paperNumber: 1,
        paperTitle: 'Tourism Paper 1',
        model: 'model-a',
        reviewerModel: 'model-b',
        budgetMinutes: 15,
        requestTimeoutSeconds: 150,
        startedAtMs: 1000,
        finishedAtMs: 61000,
        status: GenerationStatus.partial,
        summary: 'Half the paper arrived.',
        reasoningSummary: 'Summary text',
        reasoningFromProvider: true,
        promptTokens: 12,
        completionTokens: 34,
        requests: 2,
        retries: 1,
        attempts: 2,
        repairs: const ['Retry: timeout'],
        checks: const [
          GenCheck(name: 'Mark total', passed: false, detail: '40 of 200', kind: 'markTotal')
        ],
        stages: [
          StageSpan(
            stage: GenStage.writing,
            label: 'Writing',
            startedAtMs: 1000,
            endedAtMs: 61000,
            note: 'streamed',
          )
        ],
        partialNote: 'Sections B to E are missing.',
      );

      final decoded = GenerationLog.decode(log.encode());
      expect(decoded.id, log.id);
      expect(decoded.status, GenerationStatus.partial);
      expect(decoded.elapsedSeconds, 60);
      expect(decoded.reasoningFromProvider, isTrue);
      expect(decoded.repairs.single, 'Retry: timeout');
      expect(decoded.checks.single.kind, 'markTotal');
      expect(decoded.stages.single.stage, GenStage.writing);
      expect(decoded.partialNote, contains('missing'));
    });

    test('defaults a missing budget to 23 minutes', () {
      final decoded = GenerationLog.fromJson({'id': 'x', 'kind': 'mark'});
      expect(decoded.budgetMinutes, 23);
      expect(decoded.requestTimeoutSeconds, 150);
      expect(decoded.reasoningFromProvider, isFalse);
    });
  });

  group('PartialPaperSalvage', () {
    test('keeps complete sections from a cut-off JSON answer', () {
      const text = '{"title":"Paper","sections":['
          '{"title":"A","questions":[{"number":"1.1","prompt":"One","marks":2,"type":"short",'
          '"memo":{"answer":"a","rubric":["1 mark: a"]}}]},'
          '{"title":"B","questions":[{"number":"2.1","prompt":"Two","mar';
      final subject = CapsData.subjectOrThrow('english');
      final spec = subject.paper(1)!;
      final paper = PartialPaperSalvage.build(
        text: text,
        spec: spec,
        subject: subject,
        difficulty: 'Standard',
        year: 2026,
        session: 'November',
      );
      expect(paper, isNotNull);
      expect(paper!.sections.length, 1);
      expect(paper.sections.first.title, 'A');
      expect(paper.sections.first.questions.length, 1);
    });

    test('returns null when no section is complete', () {
      const text = '{"sections":[{"title":"A","questions":[{"number":"1.1"';
      final subject = CapsData.subjectOrThrow('english');
      final paper = PartialPaperSalvage.build(
        text: text,
        spec: subject.paper(1)!,
        subject: subject,
        difficulty: 'Standard',
        year: 2026,
        session: 'November',
      );
      expect(paper, isNull);
    });

    test('describes what finished and what is missing', () {
      final subject = CapsData.subjectOrThrow('english');
      final spec = subject.paper(1)!;
      final described = PartialPaperSalvage.describe(null, spec);
      expect(described.finished, isEmpty);
      expect(described.missing.length, spec.sections.length);
    });
  });

  group('Setter stops at the time budget', () {
    test('saves complete sections and reports what is missing', () async {
      var now = DateTime(2026, 1, 1, 9);
      final tracker = ThinkingTracker(
        kind: 'generate',
        subjectId: 'english',
        subjectName: 'English Home Language',
        paperNumber: 1,
        paperTitle: 'English Paper 1',
        model: 'test-model',
        budgetMinutes: 15,
        clock: () => now,
      );

      final chunks = [
        '{"title":"Test paper","sections":[',
        '{"title":"Comprehension","instructions":"Read the text.",'
            '"questions":[{"number":"1.1","prompt":"What is the main idea?",'
            '"marks":2,"type":"short","memo":{"answer":"The main idea.",'
            '"rubric":["1 mark: main idea","1 mark: explanation"]}}]},',
        '{"title":"Summary","questions":[{"number":"2.1","prompt":"Summarise',
      ];

      final client = AiClient(
        baseUrl: 'https://example.test/v1',
        apiKey: '',
        // The clock moves past the deadline while the answer streams.
        httpClient: streamingClient(chunks, afterEach: () {
          now = now.add(const Duration(minutes: 6));
        }),
      );
      final settings = AppSettings(
        baseUrl: 'https://example.test/v1',
        setterModel: 'test-model',
        aiMasterEnabled: true,
      );
      final setter = ExamSetterService(client, settings);
      final subject = CapsData.subjectOrThrow('english');
      final spec = subject.paper(1)!;

      final outcome = await setter.generate(
        subject: subject,
        spec: spec,
        tracker: tracker,
      );

      expect(outcome.complete, isFalse);
      expect(outcome.paper.sections.length, 1);
      expect(outcome.note, contains('Partial'));
      expect(tracker.expired, isTrue);
      expect(tracker.status, GenerationStatus.stopped);
      expect(tracker.toLog().reasoningFromProvider, isFalse);
      expect(outcome.missingSections, isNotEmpty);
    });

    test('does not start a request after the deadline', () async {
      var now = DateTime(2026, 1, 1, 9);
      final tracker = ThinkingTracker(
        kind: 'generate',
        subjectId: 'english',
        subjectName: 'English',
        paperNumber: 1,
        paperTitle: 'Paper',
        model: 'test-model',
        budgetMinutes: 15,
        clock: () => now,
      );
      now = now.add(const Duration(minutes: 16));

      final client = AiClient(
        baseUrl: 'https://example.test/v1',
        apiKey: '',
        httpClient: MockClient((request) async => http.Response('{}', 200)),
      );
      final settings = AppSettings(
        baseUrl: 'https://example.test/v1',
        setterModel: 'test-model',
        aiMasterEnabled: true,
      );
      final subject = CapsData.subjectOrThrow('english');

      expect(
        () => ExamSetterService(client, settings).generate(
          subject: subject,
          spec: subject.paper(1)!,
          tracker: tracker,
        ),
        throwsA(isA<AiException>()),
      );
    });
  });

  group('AI client', () {
    test('reads streamed content and token usage', () async {
      final stream = () async* {
        yield utf8.encode('data: ${jsonEncode({
              'choices': [
                {
                  'delta': {'content': 'Hello '}
                }
              ]
            })}\n\n');
        yield utf8.encode('data: ${jsonEncode({
              'choices': [
                {'delta': <String, dynamic>{}}
              ],
              'usage': {'prompt_tokens': 12, 'completion_tokens': 7}
            })}\n\n');
        yield utf8.encode('data: ${jsonEncode({
              'choices': [
                {
                  'delta': {'content': 'world'}
                }
              ]
            })}\n\n');
        yield utf8.encode('data: [DONE]\n\n');
      }();

      final client = AiClient(
        baseUrl: 'https://example.test/v1',
        apiKey: '',
        httpClient: MockClient.streaming((request, bodyStream) async {
          return http.StreamedResponse(stream, 200,
              headers: {'content-type': 'text/event-stream'});
        }),
      );

      final seen = <String>[];
      final result = await client.stream(
        model: 'test-model',
        messages: const [AiMessage('user', 'hi')],
        onText: seen.add,
      );

      expect(result.text, 'Hello world');
      expect(seen.join(), 'Hello world');
      expect(result.promptTokens, 12);
      expect(result.completionTokens, 7);
      expect(result.streamed, isTrue);
    });

    test('reads reasoning deltas when a provider sends them', () async {
      final stream = () async* {
        yield utf8.encode('data: ${jsonEncode({
              'choices': [
                {
                  'delta': {'reasoning_content': 'Think first. '}
                }
              ]
            })}\n\n');
        yield utf8.encode('data: ${jsonEncode({
              'choices': [
                {
                  'delta': {'content': 'Answer'}
                }
              ]
            })}\n\n');
        yield utf8.encode('data: [DONE]\n\n');
      }();

      final client = AiClient(
        baseUrl: 'https://example.test/v1',
        apiKey: '',
        httpClient: MockClient.streaming((request, bodyStream) async {
          return http.StreamedResponse(stream, 200,
              headers: {'content-type': 'text/event-stream'});
        }),
      );

      final reasoning = <String>[];
      final result = await client.stream(
        model: 'test-model',
        messages: const [AiMessage('user', 'hi')],
        onReasoning: reasoning.add,
      );

      expect(result.text, 'Answer');
      expect(reasoning.join(), 'Think first. ');
    });

    test('falls back to a normal JSON answer when the server does not stream', () async {
      final client = AiClient(
        baseUrl: 'https://example.test/v1',
        apiKey: '',
        httpClient: MockClient((request) async => http.Response(
              jsonEncode({
                'model': 'plain-model',
                'choices': [
                  {
                    'message': {'content': 'Plain answer'}
                  }
                ],
                'usage': {'prompt_tokens': 3, 'completion_tokens': 4},
              }),
              200,
              headers: {'content-type': 'application/json'},
            )),
      );

      final result = await client.stream(
        model: 'test-model',
        messages: const [AiMessage('user', 'hi')],
      );

      expect(result.text, 'Plain answer');
      expect(result.streamed, isFalse);
      expect(result.totalTokens, 7);
    });
  });
group('Fresh generation state', () {
    test('a fresh generation starts with empty state', () {
      final tracker = ThinkingTracker(
        kind: 'generate',
        subjectId: 'english',
        subjectName: 'English Home Language',
        paperNumber: 1,
        paperTitle: 'English Paper 1',
        model: 'test-model',
        budgetMinutes: 15,
      );
      expect(tracker.excerpt, isEmpty);
      expect(tracker.reasoningSummary, isEmpty);
      expect(tracker.reasoningFromProvider, isFalse);
      expect(tracker.checks, isEmpty);
      expect(tracker.repairs, isEmpty);
      expect(tracker.requests, 0);
      expect(tracker.retries, 0);
      expect(tracker.currentStage, GenStage.queued);
    });

    test('reset clears a reused tracker', () {
      final now = DateTime(2026, 1, 1, 9);
      final tracker = ThinkingTracker(
        kind: 'generate',
        subjectId: 'english',
        subjectName: 'English',
        paperNumber: 1,
        paperTitle: 'Paper',
        model: 'm',
        budgetMinutes: 15,
        clock: () => now,
      );
      tracker.pushText('old paper text');
      tracker.pushReasoning('old reasoning');
      tracker.countRequest();
      tracker.noteRepair('old repair');
      tracker.reset();
      expect(tracker.excerpt, isEmpty);
      expect(tracker.reasoningSummary, isEmpty);
      expect(tracker.reasoningFromProvider, isFalse);
      expect(tracker.checks, isEmpty);
      expect(tracker.repairs, isEmpty);
      expect(tracker.requests, 0);
      expect(tracker.currentStage, GenStage.queued);
    });
  });

  group('JSON extraction', () {
    test('parsing succeeds with fenced JSON', () {
      const raw = 'Here is the paper:\n```json\n{"sections":[],"title":"P"}\n```\nThanks';
      final json = PaperValidator.extractJson(raw);
      expect(json['title'], 'P');
      expect(json['sections'], isA<List>());
    });

    test('parsing succeeds with text around JSON', () {
      const raw = 'Sure thing: {"a": 1, "b": [2, 3]} hope that helps';
      final json = PaperValidator.extractJson(raw);
      expect(json['a'], 1);
      expect(json['b'], [2, 3]);
    });

    test('throws when no JSON object is present', () {
      expect(() => PaperValidator.extractJson('no json here'), throwsA(isA<FormatException>()));
    });
  });

  group('Reasoning-only model', () {
    test('fails cleanly with a repair pass attempted', () async {
      var now = DateTime(2026, 1, 1, 9);
      final tracker = ThinkingTracker(
        kind: 'generate',
        subjectId: 'english',
        subjectName: 'English Home Language',
        paperNumber: 1,
        paperTitle: 'English Paper 1',
        model: 'reasoning-model',
        budgetMinutes: 15,
        clock: () => now,
      );

      final client = AiClient(
        baseUrl: 'https://example.test/v1',
        apiKey: '',
        httpClient: MockClient.streaming((request, bodyStream) async {
          final stream = () async* {
            yield utf8.encode('data: ${jsonEncode({
                  'choices': [
                    {'delta': {'reasoning_content': 'Thinking about (5 marks)...'}}
                  ]
                })}\n\n');
            yield utf8.encode('data: [DONE]\n\n');
          }();
          return http.StreamedResponse(
            stream,
            200,
            headers: {'content-type': 'text/event-stream'},
          );
        }),
      );
      final settings = AppSettings(
        baseUrl: 'https://example.test/v1',
        setterModel: 'reasoning-model',
        aiMasterEnabled: true,
      );
      final setter = ExamSetterService(client, settings);
      final subject = CapsData.subjectOrThrow('english');
      final spec = subject.paper(1)!;

      expect(
        () => setter.generate(subject: subject, spec: spec, tracker: tracker),
        throwsA(isA<AiException>()),
      );

      // Give the async expectation time to settle? generate completes synchronously enough.
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(tracker.repairs, isNotEmpty);
      expect(tracker.attempts, greaterThan(1));
      expect(tracker.requests, greaterThan(1));
    });
  });

  group('Moderator parsing', () {
    test('parses fenced JSON', () async {
      final subject = CapsData.subjectOrThrow('english');
      final spec = subject.paper(1)!;
      final paper = englishPaper1();
      final tracker = ThinkingTracker(
        kind: 'review',
        subjectId: subject.id,
        subjectName: subject.name,
        paperNumber: 1,
        paperTitle: 'English Paper 1',
        model: 'moderator-model',
        budgetMinutes: 15,
      );

      final chunks = [
        '```json\n{"score":80,"approved":true,"summary":"Looks good","issues":[]}\n```',
      ];
      final client = AiClient(
        baseUrl: 'https://example.test/v1',
        apiKey: '',
        httpClient: streamingClient(chunks),
      );
      final settings = AppSettings(
        baseUrl: 'https://example.test/v1',
        reviewerModel: 'moderator-model',
        aiMasterEnabled: true,
      );
      final reviewer = ReviewerService(client, settings);

      final report = await reviewer.review(paper, spec, tracker: tracker);
      expect(report.summary, 'Looks good');
      expect(report.issues, isEmpty);
    });

    test('parses JSON with text around it', () async {
      final subject = CapsData.subjectOrThrow('english');
      final spec = subject.paper(1)!;
      final paper = englishPaper1();

      final chunks = [
        'Here you go: {"score":75,"approved":false,"summary":"Needs polish","issues":[]}',
      ];
      final client = AiClient(
        baseUrl: 'https://example.test/v1',
        apiKey: '',
        httpClient: streamingClient(chunks),
      );
      final settings = AppSettings(
        baseUrl: 'https://example.test/v1',
        reviewerModel: 'moderator-model',
        aiMasterEnabled: true,
      );
      final reviewer = ReviewerService(client, settings);

      final report = await reviewer.review(paper, spec);
      expect(report.summary, 'Needs polish');
    });

    test('reasoning-only failure attempts a repair pass', () async {
      var now = DateTime(2026, 1, 1, 9);
      final tracker = ThinkingTracker(
        kind: 'review',
        subjectId: 'english',
        subjectName: 'English Home Language',
        paperNumber: 1,
        paperTitle: 'English Paper 1',
        model: 'reasoning-model',
        budgetMinutes: 15,
        clock: () => now,
      );
      final subject = CapsData.subjectOrThrow('english');
      final spec = subject.paper(1)!;
      final paper = englishPaper1();

      final client = AiClient(
        baseUrl: 'https://example.test/v1',
        apiKey: '',
        httpClient: MockClient.streaming((request, bodyStream) async {
          final stream = () async* {
            yield utf8.encode('data: ${jsonEncode({
                  'choices': [
                    {'delta': {'reasoning_content': 'Thinking about the paper...'}}
                  ]
                })}\n\n');
            yield utf8.encode('data: [DONE]\n\n');
          }();
          return http.StreamedResponse(
            stream,
            200,
            headers: {'content-type': 'text/event-stream'},
          );
        }),
      );
      final settings = AppSettings(
        baseUrl: 'https://example.test/v1',
        reviewerModel: 'reasoning-model',
        aiMasterEnabled: true,
      );
      final reviewer = ReviewerService(client, settings);

      expect(
        () => reviewer.review(paper, spec, tracker: tracker),
        throwsA(isA<AiException>()),
      );

      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(tracker.repairs, isNotEmpty);
      expect(tracker.attempts, greaterThan(1));
      expect(tracker.requests, greaterThan(1));
    });
  });
}
