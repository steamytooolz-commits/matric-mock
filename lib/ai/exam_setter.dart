import '../data/caps_data.dart';
import '../data/models.dart';
import '../data/paper_validator.dart';
import '../data/settings.dart';
import 'ai_client.dart';
import 'thinking.dart';

/// What one setter run produced. [complete] says whether the whole paper
/// arrived and passed the local checks.
class SetterOutcome {
  const SetterOutcome({
    required this.paper,
    required this.complete,
    required this.note,
    this.finishedSections = const [],
    this.missingSections = const [],
  });

  final Paper paper;
  final bool complete;
  final String note;
  final List<String> finishedSections;
  final List<String> missingSections;
}

/// Generates a full CAPS-shaped paper as structured JSON, then validates it
/// before anything is saved.
///
/// The run works to the tracker's time budget. When the budget runs out it
/// keeps the complete sections that arrived instead of throwing them away.
class ExamSetterService {
  ExamSetterService(this._client, this._settings);

  final AiClient _client;
  final AppSettings _settings;

  static const _perRequestTimeout = Duration(seconds: 150);

  Duration _timeoutFor(ThinkingTracker? tracker) {
    if (tracker == null) return _perRequestTimeout;
    final left = Duration(seconds: tracker.remainingSeconds);
    if (left <= Duration.zero) return const Duration(seconds: 1);
    return left < _perRequestTimeout ? left : _perRequestTimeout;
  }

  Future<SetterOutcome> generate({
    required SubjectSpec subject,
    required PaperSpec spec,
    String difficulty = 'Standard',
    int? year,
    String session = 'November',
    String? focusTopic,
    ThinkingTracker? tracker,
    bool finishRun = true,
    void Function(String status)? onStatus,
  }) async {
    final t = tracker;
    t?.reset();
    if (t != null && t.expired) {
      throw AiException('The time budget ran out before the request started.');
    }

    t?.setStage(GenStage.planning,
        note: '${spec.label}: ${spec.totalMarks} marks, ${spec.durationMinutes} min');
    onStatus?.call('Planning the paper...');

    final messages = [
      const AiMessage(
        'system',
        'You are a South African Department of Basic Education exam setter and '
        'moderator for Grade 12 CAPS. You write accurate, original, fair papers '
        'with complete marking guidelines. Answer with one JSON object only. '
        'Do not include reasoning, explanation or markdown fences.',
      ),
      AiMessage('user', _setterPrompt(subject, spec, difficulty, year, session, focusTopic)),
    ];

    t?.setStage(GenStage.writing, note: 'Model is sending the paper JSON');
    onStatus?.call('Writing the paper...');
    t?.countRequest();

    AiResult raw;
    try {
      raw = await _client.stream(
        model: _settings.setterModel,
        messages: messages,
        temperature: 0.75,
        maxTokens: 16384,
        jsonMode: true,
        timeout: _timeoutFor(t),
        shouldStop: () => t?.expired ?? false,
        onText: t?.pushText,
        onReasoning: t?.pushReasoning,
        onUsage: (prompt, completion) => t?.addUsage(prompt: prompt, completion: completion),
        onRetry: (attempt, reason) {
          t?.noteRetry(reason);
          onStatus?.call('Retrying (attempt $attempt)...');
        },
      );
    } on AiException catch (e) {
      if (t != null && t.excerpt.trim().isNotEmpty) {
        final partial = _salvage(t.excerpt, subject, spec, difficulty, year, session);
        if (partial != null) {
          return _partialOutcome(t, partial, spec, e.message, finishRun: finishRun);
        }
      }
      rethrow;
    }

    onStatus?.call('Checking the paper...');

    // Try to read JSON from the model's text first, then from any reasoning it
    // sent. A reasoning-only model leaves `text` empty and puts everything in
    // reasoning, which we treat as a clear, non-retryable failure below.
    late Paper paper;
    ParseFailure? parseFailure;
    try {
      paper = _parse(raw.text, subject, spec, difficulty, year, session);
    } catch (e) {
      final salvaged = _salvage(raw.text, subject, spec, difficulty, year, session) ??
          _salvage(raw.reasoning, subject, spec, difficulty, year, session);
      if (salvaged != null) {
        paper = salvaged;
      } else if (raw.truncated || (t?.expired ?? false)) {
        if (finishRun) {
          t?.finish(
            status: GenerationStatus.stopped,
            summary: 'The time budget ran out before a usable paper arrived.',
            partialNote: 'No sections were complete, so nothing could be saved.',
            error: e.toString(),
          );
        }
        throw AiException(
          'The time budget ran out before a usable paper arrived. '
          'Nothing was saved. Try again or raise the time budget in Settings.',
        );
      } else {
        parseFailure = ParseFailure(e.toString(), raw.reasoning.trim().isNotEmpty && raw.text.trim().isEmpty);
      }
    }

    // If parsing failed, attempt repair passes before giving up, so the run
    // records at least one repair attempt instead of stopping at zero.
    if (parseFailure != null) {
      Paper? repairedPaper;
      for (var i = 0; i < 2; i++) {
        if (t != null && t.expired) break;
        final attemptNo = i + 1;
        t?.countAttempt();
        t?.setStage(GenStage.fixing, note: 'Repair pass $attemptNo of 2');
        onStatus?.call('Fixing unreadable JSON (pass $attemptNo)...');
        t?.noteRepair('Parse repair pass $attemptNo: could not read the JSON paper.');
        t?.countRequest();
        try {
          final repair = await _client.stream(
            model: _settings.setterModel,
            messages: [
              ...messages,
              AiMessage('assistant', (raw.text.isNotEmpty ? raw.text : raw.reasoning).length > 60000
                  ? (raw.text.isNotEmpty ? raw.text : raw.reasoning).substring(0, 60000)
                  : (raw.text.isNotEmpty ? raw.text : raw.reasoning)),
              AiMessage(
                'user',
                'Your previous answer could not be read as JSON. Return the COMPLETE '
                    'paper as one JSON object only. No reasoning, no markdown fences, '
                    'no prose. Keep the mark totals at exactly ${spec.totalMarks}.',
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
          final candidate = _tryParse(repair.text, subject, spec, difficulty, year, session) ??
              _salvage(repair.text, subject, spec, difficulty, year, session) ??
              _salvage(repair.reasoning, subject, spec, difficulty, year, session);
          if (candidate != null) {
            repairedPaper = candidate;
            raw = repair;
            break;
          }
          t?.noteRepair('Repair pass $attemptNo returned no readable JSON.');
        } on AiException catch (e) {
          t?.noteRepair('Repair pass $attemptNo could not finish: ${e.message}');
        }
      }

      if (repairedPaper == null) {
        if (parseFailure.reasoningOnly) {
          throw AiException(
            'The model returned reasoning but no JSON paper. It may be a '
            'reasoning-only model that cannot return JSON. Try a non-reasoning '
            'model in Settings.',
          );
        }
        throw AiException('The AI paper could not be read: ${parseFailure.message}');
      }
      paper = repairedPaper;
    }

    t?.setStage(GenStage.checkingMarks, note: 'Totals, memo and CAPS structure');
    var result = PaperValidator.validate(paper, spec);
    t?.addChecks(GenerationLog.paperChecks(paper, spec));

    var attempts = 0;
    while (!result.isValid && attempts < 2) {
      if (t != null && t.expired) {
        return _partialOutcome(
          t,
          paper,
          spec,
          'The time budget ran out while checking the marks.',
          finishRun: finishRun,
        );
      }
      attempts++;
      t?.countAttempt();
      t?.setStage(GenStage.fixing, note: 'Repair pass $attempts of 2');
      onStatus?.call('Fixing mark errors (pass $attempts)...');
      t?.noteRepair('Mark repair pass $attempts: ${result.errors.take(3).join('; ')}');

      final errors = result.errors.take(14).join('\n- ');
      t?.countRequest();
      AiResult repair;
      try {
        repair = await _client.stream(
          model: _settings.setterModel,
          messages: [
            ...messages,
            AiMessage('assistant', raw.text.length > 60000
                ? raw.text.substring(0, 60000)
                : raw.text),
            AiMessage(
              'user',
              'Your paper failed validation with these errors:\n- $errors\n\n'
                  'Return the COMPLETE corrected paper as one JSON object. Keep every '
                  'question, fix the mark totals so they total exactly ${spec.totalMarks}, '
                  'and keep the memo complete. JSON only.',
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
      } on AiException catch (e) {
        t?.noteRepair('Repair pass $attempts could not finish: ${e.message}');
        break;
      }

      final repaired = _salvage(repair.text, subject, spec, difficulty, year, session) ??
          _tryParse(repair.text, subject, spec, difficulty, year, session);
      if (repaired == null) {
        t?.noteRepair('Repair pass $attempts returned no readable JSON.');
        break;
      }
      paper = repaired;
      raw = repair;
      result = PaperValidator.validate(paper, spec);
      t?.addChecks(GenerationLog.paperChecks(paper, spec));
    }

    if (!result.isValid) {
      return _partialOutcome(
        t,
        paper,
        spec,
        'Some checks still fail: ${result.errors.take(3).join(' ')}',
        finishRun: finishRun,
      );
    }

    final warnings = result.warnings;
    final finished =
        paper.sections.map((s) => '${s.title} (${s.marks} marks)').toList(growable: false);
    if (finishRun) {
      t?.finish(
        status: GenerationStatus.complete,
        summary: 'Full paper written and checked: ${paper.computedMarks} of '
            '${spec.totalMarks} marks in ${paper.sections.length} sections.',
        paperId: paper.id,
      );
    } else {
      t?.paperId = paper.id;
    }
    return SetterOutcome(
      paper: paper.copyWith(
        notes: warnings.isEmpty ? null : 'Validation notes: ${warnings.join(' ')}',
      ),
      complete: true,
      note: 'Complete paper saved.',
      finishedSections: finished,
    );
  }

  SetterOutcome _partialOutcome(
    ThinkingTracker? t,
    Paper paper,
    PaperSpec spec,
    String why, {
    bool finishRun = true,
  }) {
    final described = PartialPaperSalvage.describe(paper, spec);
    final saved = paper.computedMarks;
    final note = 'Partial paper saved: ${paper.sections.length} of '
        '${spec.sections.length} sections, $saved of ${spec.totalMarks} marks. '
        'Missing: ${described.missing.isEmpty ? 'nothing' : described.missing.join(', ')}. '
        '$why';
    t?.partialNote = note;
    t?.paperId = paper.id;
    if (finishRun) {
      t?.finish(
        status: t.expired ? GenerationStatus.stopped : GenerationStatus.partial,
        summary: 'The paper is not complete. What arrived was saved so nothing is lost.',
        partialNote: note,
        paperId: paper.id,
      );
    }
    return SetterOutcome(
      paper: paper.copyWith(
        status: 'draft',
        notes: 'PARTIAL PAPER. $note',
      ),
      complete: false,
      note: note,
      finishedSections: described.finished,
      missingSections: described.missing,
    );
  }

  Paper? _tryParse(
    String raw,
    SubjectSpec subject,
    PaperSpec spec,
    String difficulty,
    int? year,
    String session,
  ) {
    try {
      return _parse(raw, subject, spec, difficulty, year, session);
    } catch (_) {
      return null;
    }
  }

  Paper? _salvage(
    String raw,
    SubjectSpec subject,
    PaperSpec spec,
    String difficulty,
    int? year,
    String session,
  ) =>
      PartialPaperSalvage.build(
        text: raw,
        spec: spec,
        subject: subject,
        difficulty: difficulty,
        year: year,
        session: session,
      );

  Paper _parse(String raw, SubjectSpec subject, PaperSpec spec, String difficulty, int? year,
      String session) {
    final json = PaperValidator.extractJson(raw);
    return PaperValidator.toPaper(json, spec, subject.id,
        difficulty: difficulty, year: year, session: session);
  }

  String _setterPrompt(SubjectSpec subject, PaperSpec spec, String difficulty, int? year,
      String session, String? focusTopic) {
    final sections = spec.sections
        .map((s) => '  - "${s.title}": ${s.marks} marks. ${s.guidance}')
        .join('\n');
    final types = spec.sections.expand((s) => s.types).toSet().join(', ');
    return '''
Create a complete Grade 12 ${subject.name} ${spec.title} paper for the
$session ${year ?? DateTime.now().year} examinations.

OFFICIAL CAPS STRUCTURE (must be obeyed):
- Duration: ${spec.durationMinutes} minutes
- Total: ${spec.totalMarks} marks
- Sections and mark allocations:
$sections
- Question types allowed: $types
- Difficulty: $difficulty
${focusTopic == null ? '' : '- Focus the contexts on: $focusTopic'}
${spec.notes.isEmpty ? '' : '- Additional requirements: ${spec.notes}'}

REQUIREMENTS:
1. Every section's questions must add up to the exact section marks. The whole
   paper must add up to exactly ${spec.totalMarks} marks.
2. Use authentic South African contexts, names, places, prices and rand values.
   No lorem ipsum, no placeholders, no "Question 1 goes here".
3. Spread cognitive levels across Knowledge, Comprehension, Application,
   Analysis, Evaluation. Give each question a cognitiveLevel.
4. Include a full marking guideline for EVERY question, with tick-mark rubrics
   ("1 mark: ..."). Memo answers must be correct and complete.
5. Multiple-choice questions need 4 options and a zero-based correctIndex.
6. Number questions in the usual style (1.1, 1.2, 2.1 ...).
7. Use tables for data-response questions where useful. Give source texts inside
   the section instructions field.
8. Time guides: suggest seconds per question with timeGuideSeconds.

Return ONE JSON object with this exact shape:
{
  "title": "string",
  "year": ${year ?? DateTime.now().year},
  "session": "$session",
  "durationMinutes": ${spec.durationMinutes},
  "totalMarks": ${spec.totalMarks},
  "notes": "string (optional)",
  "sections": [
    {
      "title": "string",
      "instructions": "string, may include source text or data",
      "marks": 0,
      "questions": [
        {
          "number": "1.1",
          "prompt": "string",
          "marks": 2,
          "type": "mcq | short | structured | essay | data",
          "options": ["..."] ,
          "correctIndex": 0,
          "table": [["Header", "Header"], ["value", "value"]],
          "timeGuideSeconds": 120,
          "memo": {
            "answer": "model answer",
            "rubric": ["1 mark: ...", "1 mark: ..."],
            "cognitiveLevel": "Knowledge | Comprehension | Application | Analysis | Evaluation",
            "topic": "topic name"
          }
        }
      ]
    }
  ]
}
JSON only. No markdown fences, no reasoning text, no prose. Output the JSON object and nothing else.''';
  }
}


class ParseFailure {
  const ParseFailure(this.message, this.reasoningOnly);
  final String message;
  final bool reasoningOnly;
}
