import '../data/caps_data.dart';
import '../data/models.dart';
import '../data/paper_validator.dart';
import '../data/settings.dart';
import 'ai_client.dart';
import 'thinking.dart';

/// The Reviewer/Moderator role: checks a generated paper, scores it and returns
/// a report. A paper is only "approved" after a passing review.
class ReviewerService {
  ReviewerService(this._client, this._settings);

  final AiClient _client;
  final AppSettings _settings;

  static const _perRequestTimeout = Duration(seconds: 150);

  Duration _timeoutFor(ThinkingTracker? tracker) {
    if (tracker == null) return _perRequestTimeout;
    final left = Duration(seconds: tracker.remainingSeconds);
    if (left <= Duration.zero) return const Duration(seconds: 1);
    return left < _perRequestTimeout ? left : _perRequestTimeout;
  }

  Future<ModerationReport> review(
    Paper paper,
    PaperSpec spec, {
    ThinkingTracker? tracker,
  }) async {
    final t = tracker;
    final local = PaperValidator.validate(paper, spec);
    final localIssues = <ModerationIssue>[
      ...local.errors.map((e) => ModerationIssue(
            severity: 'critical',
            category: 'Mark total / structure',
            detail: e,
            suggestion: 'Correct the paper so it matches the CAPS structure.',
          )),
      ...local.warnings.map((w) => ModerationIssue(
            severity: 'minor',
            category: 'Quality',
            detail: w,
            suggestion: 'Review this point before use.',
          )),
    ];

    t?.setStage(GenStage.reviewing, note: 'Sending the paper to the moderator model');
    t?.addChecks(GenerationLog.paperChecks(paper, spec));

    final model = _settings.reviewerModel;
    final messages = [
      const AiMessage(
        'system',
        'You are a South African Grade 12 exam moderator (internal moderator). '
        'You check papers against CAPS and DBE standards. Answer with one JSON '
        'object only. Do not include reasoning, explanation or markdown fences.',
      ),
      AiMessage('user', _prompt(paper, spec)),
    ];

    var score = 0;
    var approved = false;
    var summary = '';
    final aiIssues = <ModerationIssue>[];

    if (t != null && t.expired) {
      throw AiException('The time budget ran out before the moderator could run.');
    }

    t?.countRequest();
    AiResult raw;
    try {
      raw = await _client.stream(
        model: model,
        messages: messages,
        temperature: 0.2,
        maxTokens: 16384,
        jsonMode: true,
        timeout: _timeoutFor(t),
        shouldStop: () => t?.expired ?? false,
        onText: t?.pushText,
        onReasoning: t?.pushReasoning,
        onUsage: (prompt, completion) => t?.addUsage(prompt: prompt, completion: completion),
        onRetry: (attempt, reason) => t?.noteRetry(reason),
      );
    } on AiException {
      rethrow;
    }

    Map<String, dynamic>? aiJson;
    _ParseFailure? parseFailure;
    try {
      aiJson = PaperValidator.extractJson(raw.text);
    } catch (e) {
      aiJson = _tryParseMap(raw.reasoning);
      if (aiJson == null) {
        if (raw.truncated || (t?.expired ?? false)) {
          throw AiException(
            'The time budget ran out before a usable moderator report arrived.',
          );
        }
        parseFailure = _ParseFailure(
          e.toString(),
          raw.reasoning.trim().isNotEmpty && raw.text.trim().isEmpty,
        );
      }
    }

    if (aiJson == null) {
      for (var i = 0; i < 2; i++) {
        if (t != null && t.expired) break;
        final attemptNo = i + 1;
        t?.countAttempt();
        t?.setStage(GenStage.fixing, note: 'Repair pass $attemptNo of 2');
        t?.noteRepair('Parse repair pass $attemptNo: could not read the moderator report.');
        t?.countRequest();
        try {
          final repair = await _client.stream(
            model: model,
            messages: [
              ...messages,
              AiMessage('assistant', (raw.text.isNotEmpty ? raw.text : raw.reasoning).length > 60000
                  ? (raw.text.isNotEmpty ? raw.text : raw.reasoning).substring(0, 60000)
                  : (raw.text.isNotEmpty ? raw.text : raw.reasoning)),
              const AiMessage(
                'user',
                'Your previous answer could not be read as JSON. Return the COMPLETE '
                    'moderator report as one JSON object only. No reasoning, no '
                    'markdown fences, no prose.',
              ),
            ],
            temperature: 0.2,
            maxTokens: 16384,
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
            aiJson = candidate;
            raw = repair;
            break;
          }
          t?.noteRepair('Repair pass $attemptNo returned no readable JSON.');
        } on AiException catch (e) {
          t?.noteRepair('Repair pass $attemptNo could not finish: ${e.message}');
        }
      }
    }

    if (aiJson == null) {
      if (parseFailure?.reasoningOnly == true) {
        throw AiException(
          'The model returned reasoning but no JSON report. It may be a '
          'reasoning-only model that cannot return JSON. Try a non-reasoning '
          'model in Settings.',
        );
      }
      throw AiException(
        'The moderator report could not be read: ${parseFailure?.message ?? 'No JSON object found.'}',
      );
    }

    t?.setStage(GenStage.checkingMarks, note: 'Reading the moderator report');
    score = (aiJson['score'] is num) ? (aiJson['score'] as num).round().clamp(0, 100) : 0;
    approved = aiJson['approved'] == true;
    summary = (aiJson['summary'] ?? '').toString();
    final issues = aiJson['issues'];
    if (issues is List) {
      for (final rawIssue in issues.whereType<Map>()) {
        aiIssues.add(ModerationIssue.fromJson(rawIssue.cast<String, dynamic>()));
      }
    }

    t?.addCheck(GenCheck(
      name: 'Moderator score',
      kind: 'caps',
      passed: score >= 70,
      detail: '$score/100 from the moderator model',
    ));
    t?.noteRepair(aiIssues.isEmpty
        ? 'Moderator raised no issues.'
        : 'Moderator raised ${aiIssues.length} issue(s).');

    final allIssues = [...localIssues, ...aiIssues];
    final hasCritical = allIssues.any((i) => i.severity.toLowerCase() == 'critical');
    final hasMajor = allIssues.any((i) => i.severity.toLowerCase() == 'major');
    approved = approved && !hasCritical && local.errors.isEmpty && score >= 70;
    if (hasCritical) score = score.clamp(0, 55);
    if (hasMajor) score = score.clamp(0, 79);

    t?.addCheck(GenCheck(
      name: 'Approved for use',
      kind: 'caps',
      passed: approved,
      detail: approved
          ? 'No critical or major issues.'
          : hasCritical
              ? 'Critical issues must be fixed.'
              : hasMajor
                  ? 'Major issues must be fixed.'
                  : score < 70
                      ? 'Score is below 70.'
                      : 'The moderator did not approve the paper.',
    ));

    return ModerationReport(
      score: score,
      approved: approved,
      summary: summary.isEmpty
          ? (approved ? 'Paper approved by moderation.' : 'Paper needs changes before use.')
          : summary,
      issues: allIssues,
      model: model,
      createdAtMs: DateTime.now().millisecondsSinceEpoch,
    );
  }

  /// Asks the AI to apply the moderator's suggestions to the full paper.
  Future<Paper> applyFixes(Paper paper, ModerationReport report, PaperSpec spec) async {
    final issues = report.issues
        .where((i) => i.suggestion.trim().isNotEmpty || i.detail.trim().isNotEmpty)
        .map((i) => '- [${i.severity}] ${i.category}: ${i.detail} Fix: ${i.suggestion}')
        .join('\n');
    final messages = [
      const AiMessage(
        'system',
        'You are a South African Grade 12 exam setter. You fix papers exactly as '
            'the moderator asks. Answer with one JSON object only. Do not include '
            'reasoning, explanation or markdown fences.',
      ),
      AiMessage(
        'user',
        'Here is the current paper JSON:\n\n${paper.encode()}\n\n'
            'The moderator found these issues:\n$issues\n\n'
            'Return the COMPLETE corrected paper as one JSON object. Keep the same '
            'sections and question numbering, keep the total at exactly ${spec.totalMarks} '
            'marks, and improve the memo where needed. JSON only.',
      ),
    ];

    AiResult raw;
    try {
      raw = await _client.stream(
        model: _settings.setterModel,
        messages: messages,
        temperature: 0.2,
        maxTokens: 16384,
        jsonMode: true,
      );
    } on AiException {
      rethrow;
    }

    Map<String, dynamic>? json = _tryParseMap(raw.text) ?? _tryParseMap(raw.reasoning);
    _ParseFailure? parseFailure;
    if (json == null) {
      if (raw.truncated) {
        throw AiException('The time budget ran out before a usable fixed paper arrived.');
      }
      parseFailure = _ParseFailure(
        'No JSON object found in the model response.',
        raw.reasoning.trim().isNotEmpty && raw.text.trim().isEmpty,
      );
    }

    if (json == null) {
      for (var i = 0; i < 2; i++) {
        try {
          final repair = await _client.stream(
            model: _settings.setterModel,
            messages: [
              ...messages,
              AiMessage('assistant', (raw.text.isNotEmpty ? raw.text : raw.reasoning).length > 60000
                  ? (raw.text.isNotEmpty ? raw.text : raw.reasoning).substring(0, 60000)
                  : (raw.text.isNotEmpty ? raw.text : raw.reasoning)),
              const AiMessage(
                'user',
                'Your previous answer could not be read as JSON. Return the COMPLETE '
                    'corrected paper as one JSON object only. No reasoning, no '
                    'markdown fences, no prose.',
              ),
            ],
            temperature: 0.2,
            maxTokens: 16384,
            jsonMode: true,
          );
          final candidate = _tryParseMap(repair.text) ?? _tryParseMap(repair.reasoning);
          if (candidate != null) {
            json = candidate;
            raw = repair;
            break;
          }
        } on AiException {
          // Try the next repair pass.
        }
      }
    }

    if (json == null) {
      if (parseFailure?.reasoningOnly == true) {
        throw AiException(
          'The model returned reasoning but no JSON paper. It may be a '
          'reasoning-only model that cannot return JSON. Try a non-reasoning '
          'model in Settings.',
        );
      }
      throw AiException('The fixed paper could not be read: ${parseFailure?.message ?? 'No JSON object found.'}');
    }

    final fixed = PaperValidator.toPaper(
      json,
      spec,
      paper.subjectId,
      difficulty: paper.difficulty,
      year: paper.year,
      session: paper.session,
    );
    final validation = PaperValidator.validate(fixed, spec);
    if (!validation.isValid) {
      throw AiException(
        'The fixed paper still fails checks:\n${validation.errors.take(4).join('\n')}',
      );
    }
    return fixed.copyWith(status: 'draft', moderation: report);
  }

  Map<String, dynamic>? _tryParseMap(String raw) {
    try {
      return PaperValidator.extractJson(raw);
    } catch (_) {
      return null;
    }
  }

  String _prompt(Paper paper, PaperSpec spec) {
    final structure = spec.sections.map((s) => '${s.title} = ${s.marks}').join('; ');
    return '''
Moderate this Grade 12 ${CapsData.subjectName(paper.subjectId)} ${spec.label} paper.

CAPS requirement: ${spec.totalMarks} marks, ${spec.durationMinutes} minutes.
Sections: $structure.
The paper JSON follows.

Check:
1. Mark totals per question, section and paper. Report any mismatch.
2. CAPS alignment: correct topics, paper structure, question types.
3. Cognitive spread (Knowledge, Comprehension, Application, Analysis, Evaluation).
4. Clarity of instructions and language errors.
5. Duplicate or near-duplicate questions.
6. Memo completeness and correctness: every mark must be earned by a tick.
7. Fairness and curriculum appropriateness.

PAPER JSON:
${paper.encode()}

Return JSON:
{
  "score": 0-100,
  "approved": true|false,
  "summary": "two or three sentences",
  "issues": [
    {"severity": "critical|major|minor", "category": "Mark total|CAPS alignment|Cognitive spread|Clarity|Language|Duplicates|Memo", "detail": "what is wrong", "suggestion": "exact fix"}
  ]
}
JSON only. No markdown fences, no reasoning text, no prose. Output the JSON object and nothing else.''';
  }
}

class _ParseFailure {
  const _ParseFailure(this.message, this.reasoningOnly);
  final String message;
  final bool reasoningOnly;
}