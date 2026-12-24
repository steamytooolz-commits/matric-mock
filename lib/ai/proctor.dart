import '../data/caps_data.dart';
import '../data/models.dart';
import '../data/paper_validator.dart';
import '../data/settings.dart';
import 'ai_client.dart';
import 'web_search.dart';
import 'prompts.dart';
import 'thinking.dart';

/// Result of one AI proctor review.
class ProctorOutcome {
  const ProctorOutcome({
    required this.report,
    required this.attempt,
    required this.events,
  });

  final ProctorReport report;
  final ExamAttempt attempt;
  final List<ProctorEvent> events;

  bool get failed => report.failed;

  /// The final status for the session. A proctor fail always wins over the
  /// score.
  String get finalOutcomeLabel => failed ? 'FAILED BY AI PROCTOR' : 'Passed';
}

/// Final AI proctor. Reads the whole finished session log, the learner's full
/// answers, the score and the paper, then decides whether the learner cheated.
///
/// A fail cannot be overridden by a passing score or by any later step.
class ProctorService {
  ProctorService(this._client, this._settings);

  final AiClient _client;
  final AppSettings _settings;

  static const _perRequestTimeout = Duration(seconds: 150);

  Duration _timeoutFor(ThinkingTracker? tracker) {
    if (tracker == null) return _perRequestTimeout;
    final left = Duration(seconds: tracker.remainingSeconds);
    if (left <= Duration.zero) return const Duration(seconds: 1);
    return left < _perRequestTimeout ? left : _perRequestTimeout;
  }

  Future<ProctorOutcome> evaluate({
    required ExamAttempt attempt,
    required Paper paper,
    required List<ProctorEvent> events,
    List<ExamAttempt> otherAttempts = const [],
    ThinkingTracker? tracker,
  }) async {
    final t = tracker;
    final subject = CapsData.subject(paper.subjectId);
    final spec = subject?.paper(paper.paperNumber);
    final strictness = _settings.proctoring.aiProctorStrictness;
    final model = _settings.proctorModel.trim().isEmpty
        ? _settings.markerModel
        : _settings.proctorModel;

    t?.setStage(GenStage.finalising,
        note: 'AI proctor checks ${events.length} event(s) and all answers');
    if (t != null && t.expired) {
      throw AiException('The time budget ran out before the AI proctor could run.');
    }

    final messages = <AiMessage>[
      AiMessage(
        'system',
        subject != null && spec != null
            ? ExamPrompts.proctorSystemPrompt(
                subject: subject,
                spec: spec,
                strictness: strictness,
              )
            : ExamPrompts.proctorSystemPrompt(
                subject: CapsData.english,
                spec: CapsData.english.papers.first,
                strictness: strictness,
              ),
      ),
      AiMessage(
        'user',
        ExamPrompts.proctorUserPrompt(
          paper: paper,
          attempt: attempt,
          events: events,
          otherAttempts: otherAttempts,
          strictness: strictness,
        ),
      ),
    ];

    t?.countRequest();
    var raw = await _client.stream(
      model: model,
      messages: messages,
      temperature: 0.1,
      maxTokens: 4096,
      jsonMode: true,
      timeout: _timeoutFor(t),
      shouldStop: () => t?.expired ?? false,
      onText: t?.pushText,
      onReasoning: t?.pushReasoning,
      onUsage: (prompt, completion) => t?.addUsage(prompt: prompt, completion: completion),
      onRetry: (attempt, reason) => t?.noteRetry(reason),
      webSearch: _settings.webSearchEnabled,
      webSearchClient: webSearchClientFor(_settings.webSearchProvider.name),
      onWebSearch: t?.noteWebSearch,
    );

    Map<String, dynamic>? json;
    _ParseFailure? parseFailure;
    try {
      json = PaperValidator.extractJson(raw.text);
    } catch (e) {
      json = _tryParseMap(raw.reasoning);
      if (json == null) {
        if (t?.expired ?? false) {
          throw AiException(
            'The time budget ran out before a usable proctor decision arrived.',
          );
        }
        parseFailure = _ParseFailure(
          e.toString(),
          raw.reasoning.trim().isNotEmpty && raw.text.trim().isEmpty,
        );
      }
    }

    if (json == null) {
      for (var i = 0; i < 2; i++) {
        if (t != null && t.expired) break;
        final attemptNo = i + 1;
        t?.countAttempt();
        t?.setStage(GenStage.fixing, note: 'Repair pass $attemptNo of 2');
        t?.noteRepair('Parse repair pass $attemptNo: could not read the AI proctor decision.');
        t?.countRequest();
        try {
          final repair = await _client.stream(
            model: model,
            messages: [
              ...messages,
              AiMessage('assistant', _clip(raw.text.isNotEmpty ? raw.text : raw.reasoning)),
              const AiMessage(
                'user',
                'Your previous answer could not be read as JSON. Return the COMPLETE '
                    'proctor decision as ONE JSON object only. No reasoning, no markdown '
                    'fences, no prose.',
              ),
            ],
            temperature: 0.1,
            maxTokens: 4096,
            jsonMode: true,
            timeout: _timeoutFor(t),
            shouldStop: () => t?.expired ?? false,
            onText: t?.pushText,
            onReasoning: t?.pushReasoning,
            onUsage: (prompt, completion) => t?.addUsage(prompt: prompt, completion: completion),
            onRetry: (attempt, reason) => t?.noteRetry(reason),
          );
          final candidate = _tryParseMap(repair.text) ?? _tryParseMap(repair.reasoning);
          if (candidate != null) {
            json = candidate;
            raw = repair;
            break;
          }
          t?.noteRepair('Repair pass $attemptNo returned no readable JSON.');
        } on AiException catch (e) {
          t?.noteRepair('Repair pass $attemptNo could not finish: ${e.message}');
        }
      }
    }

    if (json == null) {
      if (parseFailure?.reasoningOnly == true) {
        throw AiException(
          'The model returned reasoning but no JSON proctor decision. It may be a '
          'reasoning-only model that cannot return JSON. Try a non-reasoning model in Settings.',
        );
      }
      throw AiException(
        'The AI proctor decision could not be read: '
        '${parseFailure?.message ?? 'No JSON object found.'}',
      );
    }

    final report = _buildReport(json, model, strictness);

    // A fail is final: it is written onto the attempt and cannot be changed by
    // the score or any later marking step.
    if (report.failed) {
      attempt.proctor = report;
    } else if (attempt.proctor == null || !attempt.proctor!.failed) {
      attempt.proctor = report;
    }

    t?.addCheck(GenCheck(
      name: 'AI proctor',
      kind: 'quality',
      passed: report.passed,
      detail: report.passed
          ? (report.summary.trim().isEmpty ? 'No cheating signs found.' : report.summary)
          : report.reasonLine,
    ));
    t?.noteRepair(report.failed
        ? 'AI proctor: FAIL - ${report.reasonLine}'
        : 'AI proctor: PASS - ${report.summary}');
    if (report.failed) {
      t?.approved = false;
    }

    return ProctorOutcome(
      report: report,
      attempt: attempt,
      events: events,
    );
  }

  ProctorReport _buildReport(
    Map<String, dynamic> json,
    String model,
    ProctorAiStrictness strictness,
  ) {
    final findings = <ProctorFinding>[];
    final rawFindings = json['findings'] ?? json['issues'] ?? json['reasons'];
    if (rawFindings is List) {
      for (final entry in rawFindings) {
        if (entry is Map) {
          final finding = ProctorFinding.fromJson(entry.cast<String, dynamic>());
          if (finding.reason.trim().isNotEmpty ||
              finding.evidence.trim().isNotEmpty ||
              finding.time.trim().isNotEmpty) {
            findings.add(finding);
          }
        } else if (entry != null && entry.toString().trim().isNotEmpty) {
          findings.add(ProctorFinding(reason: entry.toString().trim(), time: '', evidence: ''));
        }
      }
    }

    final verdict = (json['verdict'] ?? json['result'] ?? json['status'] ?? '').toString();
    final verdictUpper = verdict.toUpperCase();
    final modelPassed = json['passed'] == true ||
        json['pass'] == true ||
        verdictUpper == 'PASS' ||
        verdictUpper == 'PASSED';
    final modelFailed = json['passed'] == false ||
        json['pass'] == false ||
        verdictUpper == 'FAIL' ||
        verdictUpper == 'FAILED';

    // Any finding forces a FAIL, even if the model wrote passed: true.
    final passed = modelPassed && !modelFailed && findings.isEmpty;

    if (!passed && findings.isEmpty) {
      final summary = (json['summary'] ?? json['reason'] ?? '').toString().trim();
      findings.add(ProctorFinding(
        category: 'Other',
        reason: summary.isEmpty ? 'The AI proctor found a serious integrity problem.' : summary,
        time: 'During this session',
        evidence: 'The AI proctor failed the session after reading the full session log.',
      ));
    }

    final summary = (json['summary'] ?? json['reason'] ?? '').toString().trim();
    return ProctorReport(
      passed: passed,
      summary: summary.isEmpty
          ? (passed
              ? 'The AI proctor found no cheating signs. This session passed.'
              : 'The AI proctor found cheating signs. This session fails.')
          : summary,
      findings: findings,
      model: model,
      strictness: strictness,
      checkedAtMs: DateTime.now().millisecondsSinceEpoch,
    );
  }

  String _clip(String text) => text.length > 60000 ? text.substring(0, 60000) : text;

  Map<String, dynamic>? _tryParseMap(String raw) {
    try {
      return PaperValidator.extractJson(raw);
    } catch (_) {
      return null;
    }
  }
}

class _ParseFailure {
  const _ParseFailure(this.message, this.reasoningOnly);
  final String message;
  final bool reasoningOnly;
}
