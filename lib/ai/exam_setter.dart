import '../data/caps_data.dart';
import '../data/models.dart';
import '../data/paper_validator.dart';
import '../data/settings.dart';
import 'ai_client.dart';
import 'thinking.dart';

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

class ExamSetterService {
  ExamSetterService(this._client, this._settings);

  final AiClient _client;
  final AppSettings _settings;

  static const _perRequestTimeout = Duration(seconds: 150);
  static const _sectionMaxTokens = 8192;

  Duration _timeoutFor(ThinkingTracker? tracker) {
    if (tracker == null) return _perRequestTimeout;
    final left = Duration(seconds: tracker.remainingSeconds);
    if (left <= Duration.zero) return const Duration(seconds: 1);
    return left < _perRequestTimeout ? left : _perRequestTimeout;
  }

  String _lastRawText = '';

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

    final sections = <PaperSection>[];
    var index = 0;
    while (index < spec.sections.length) {
      if (t != null && t.expired) break;
      final sectionSpec = spec.sections[index];
      final got = await _generateSection(
        subject: subject,
        spec: spec,
        sectionSpec: sectionSpec,
        sectionIndex: index,
        difficulty: difficulty,
        year: year,
        session: session,
        focusTopic: focusTopic,
        tracker: t,
        onStatus: onStatus,
      );
      if (got.isEmpty) {
        break;
      }
      sections.addAll(got);
      index += got.length;
    }

    if (sections.isEmpty && (t?.expired ?? false) && _lastRawText.trim().isNotEmpty) {
      final salvaged = PartialPaperSalvage.build(
        text: _lastRawText,
        spec: spec,
        subject: subject,
        difficulty: difficulty,
        year: year,
        session: session,
      );
      if (salvaged != null) {
        sections.addAll(salvaged.sections);
      }
    }

    if (sections.isEmpty) {
      if (t != null && t.expired) {
        if (finishRun) {
          t.finish(
            status: GenerationStatus.stopped,
            summary: 'The time budget ran out before a usable paper arrived.',
            partialNote: 'No sections were complete, so nothing could be saved.',
            error: 'The time budget ran out before a usable paper arrived.',
          );
        }
        throw AiException(
          'The time budget ran out before a usable paper arrived. '
          'Nothing was saved. Try again or raise the time budget in Settings.',
        );
      }
      final note = 'No section could be read from the model output.';
      if (finishRun) {
        t?.finish(
          status: GenerationStatus.failed,
          summary: 'The paper could not be read.',
          error: note,
        );
      }
      throw AiException('The AI paper could not be read: $note');
    }

    t?.setStage(GenStage.checkingMarks, note: 'Totals, memo and CAPS structure');
    var paper = Paper(
      id: 'ai-${DateTime.now().microsecondsSinceEpoch}',
      subjectId: subject.id,
      paperNumber: spec.number,
      title: '${subject.name} ${spec.label}',
      year: year ?? DateTime.now().year,
      session: session,
      difficulty: difficulty,
      durationMinutes: spec.durationMinutes,
      totalMarks: spec.totalMarks,
      sections: sections,
      status: 'draft',
      createdAtMs: DateTime.now().millisecondsSinceEpoch,
    );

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
            const AiMessage(
              'system',
              'You are a South African Department of Basic Education exam setter and '
                  'moderator for Grade 12 CAPS. You fix papers exactly as asked. '
                  'Answer with one JSON object only. Do not include reasoning, '
                  'explanation or markdown fences.',
            ),
            AiMessage(
              'user',
              'Here is the current paper JSON:\n\n${paper.encode()}\n\n'
                  'It failed validation with these errors:\n- $errors\n\n'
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

      final repaired = _tryParsePaper(repair.text, subject, spec, difficulty, year, session) ??
          _tryParsePaper(repair.reasoning, subject, spec, difficulty, year, session);
      if (repaired == null) {
        t?.noteRepair('Repair pass $attempts returned no readable JSON.');
        break;
      }
      paper = repaired;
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

  Future<List<PaperSection>> _generateSection({
    required SubjectSpec subject,
    required PaperSpec spec,
    required PaperSectionSpec sectionSpec,
    required int sectionIndex,
    required String difficulty,
    int? year,
    required String session,
    String? focusTopic,
    ThinkingTracker? tracker,
    void Function(String status)? onStatus,
  }) async {
    final t = tracker;
    final messages = <AiMessage>[
      const AiMessage(
        'system',
        'You are a South African Department of Basic Education exam setter and '
            'moderator for Grade 12 CAPS. You write accurate, original, fair '
            'questions with complete marking guidelines. Answer with one JSON '
            'object only. Do not include reasoning, explanation or markdown '
            'fences.',
      ),
      AiMessage('user', _sectionPrompt(subject, spec, sectionSpec, sectionIndex, difficulty, year, session, focusTopic)),
    ];

    for (var attempt = 0; attempt < 3; attempt++) {
      if (t != null && t.expired) return const [];
      if (attempt > 0) {
        t?.countAttempt();
        t?.setStage(GenStage.fixing, note: 'Retry $attempt of 2 for ${sectionSpec.title}');
        t?.noteRepair('Section output was cut off or unreadable; retrying.');
        onStatus?.call('Retrying ${sectionSpec.title}...');
      } else {
        t?.setStage(GenStage.writing, note: 'Writing ${sectionSpec.title}');
        onStatus?.call('Writing ${sectionSpec.title}...');
      }

      t?.countRequest();
      AiResult raw;
      try {
        raw = await _client.stream(
          model: _settings.setterModel,
          messages: messages,
          temperature: 0.75,
          maxTokens: _sectionMaxTokens,
          jsonMode: true,
          timeout: _timeoutFor(t),
          shouldStop: () => t?.expired ?? false,
          onText: t?.pushText,
          onReasoning: t?.pushReasoning,
          onUsage: (prompt, completion) => t?.addUsage(prompt: prompt, completion: completion),
          onRetry: (attempt, reason) => t?.noteRetry(reason),
        );
      } on AiException catch (e) {
        t?.noteRepair('Section request failed: ${e.message}');
        continue;
      }

      _lastRawText = raw.text.isNotEmpty ? raw.text : raw.reasoning;

      var parsed = _parseSectionsFromResult(raw, subject, spec, sectionSpec, sectionIndex, difficulty, year, session);
      if (parsed.isNotEmpty) {
        return parsed;
      }

      if (t != null && t.expired) return const [];
      t?.countAttempt();
      t?.setStage(GenStage.fixing, note: 'Repair pass ${attempt + 1} of 2');
      t?.noteRepair('Parse repair: could not read ${sectionSpec.title}.');
      t?.countRequest();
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
                  'section as one JSON object only. No reasoning, no markdown '
                  'fences, no prose. Keep the mark total exact.',
            ),
          ],
          temperature: 0.2,
          maxTokens: _sectionMaxTokens,
          jsonMode: true,
          timeout: _timeoutFor(t),
          shouldStop: () => t?.expired ?? false,
          onText: t?.pushText,
          onReasoning: t?.pushReasoning,
          onUsage: (prompt, completion) => t?.addUsage(prompt: prompt, completion: completion),
          onRetry: (attempt, reason) => t?.noteRetry(reason),
        );
        _lastRawText = repair.text.isNotEmpty ? repair.text : repair.reasoning;
        parsed = _parseSectionsFromResult(repair, subject, spec, sectionSpec, sectionIndex, difficulty, year, session);
        if (parsed.isNotEmpty) {
          return parsed;
        }
        t?.noteRepair('Repair pass ${attempt + 1} returned no readable JSON.');
      } on AiException catch (e) {
        t?.noteRepair('Repair pass ${attempt + 1} could not finish: ${e.message}');
      }
    }
    return const [];
  }

  List<PaperSection> _parseSectionsFromResult(
    AiResult raw,
    SubjectSpec subject,
    PaperSpec spec,
    PaperSectionSpec sectionSpec,
    int sectionIndex,
    String difficulty,
    int? year,
    String session,
  ) {
    final text = raw.text.isNotEmpty ? raw.text : raw.reasoning;
    if (text.trim().isEmpty) return const [];

    try {
      final section = _parseSection(text, sectionSpec, sectionIndex);
      return [section];
    } catch (_) {}

    try {
      final json = PaperValidator.extractJson(text);
      final rawSections = json['sections'];
      if (rawSections is List && rawSections.isNotEmpty) {
        final sections = <PaperSection>[];
        for (var i = 0; i < rawSections.length; i++) {
          final rawSection = rawSections[i];
          if (rawSection is Map) {
            sections.add(PaperSection.fromJson(rawSection.cast<String, dynamic>(), index: i));
          }
        }
        if (sections.isNotEmpty) return sections;
      }
    } catch (_) {}

    if (raw.truncated || raw.finishReason == 'length') {
      final salvaged = PartialPaperSalvage.build(
        text: text,
        spec: spec,
        subject: subject,
        difficulty: difficulty,
        year: year,
        session: session,
      );
      if (salvaged != null && salvaged.sections.isNotEmpty) {
        return salvaged.sections;
      }
    }
    return const [];
  }

  PaperSection _parseSection(String raw, PaperSectionSpec spec, int index) {
    final json = PaperValidator.extractJson(raw);
    var sectionJson = json;
    if (json['sections'] is List && (json['sections'] as List).isNotEmpty) {
      final first = (json['sections'] as List).first;
      if (first is Map) sectionJson = first.cast<String, dynamic>();
    } else if (json['section'] is Map) {
      sectionJson = (json['section'] as Map).cast<String, dynamic>();
    }
    final map = Map<String, dynamic>.from(sectionJson);
    map['title'] = (map['title'] ?? spec.title).toString();
    final section = PaperSection.fromJson(map, index: index);
    if (section.questions.isEmpty) {
      throw const FormatException('The section has no questions.');
    }
    return section;
  }

  Paper? _tryParsePaper(
    String raw,
    SubjectSpec subject,
    PaperSpec spec,
    String difficulty,
    int? year,
    String session,
  ) {
    try {
      final json = PaperValidator.extractJson(raw);
      return PaperValidator.toPaper(json, spec, subject.id,
          difficulty: difficulty, year: year, session: session);
    } catch (_) {
      return null;
    }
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

  String _sectionPrompt(
    SubjectSpec subject,
    PaperSpec spec,
    PaperSectionSpec sectionSpec,
    int sectionIndex,
    String difficulty,
    int? year,
    String session,
    String? focusTopic,
  ) {
    final types = sectionSpec.types.join(', ');
    final numberBase = sectionIndex + 1;
    return '''
Create ONLY Section ${sectionIndex + 1} of a Grade 12 ${subject.name} ${spec.title} paper
for the $session ${year ?? DateTime.now().year} examinations.

OFFICIAL CAPS STRUCTURE (whole paper):
- Duration: ${spec.durationMinutes} minutes
- Total: ${spec.totalMarks} marks
- Sections: ${spec.sections.map((s) => '${s.title} = ${s.marks}').join('; ')}

THIS SECTION ONLY:
- Title: ${sectionSpec.title}
- Marks for this section: ${sectionSpec.marks} (must total exactly ${sectionSpec.marks})
- Guidance: ${sectionSpec.guidance}
- Question types allowed: $types
- Difficulty: $difficulty
${focusTopic == null ? '' : '- Focus the contexts on: $focusTopic'}

REQUIREMENTS:
1. The questions in this section must add up to exactly ${sectionSpec.marks} marks.
2. Use authentic South African contexts, names, places, prices and rand values.
3. Spread cognitive levels across Knowledge, Comprehension, Application,
   Analysis, Evaluation. Give each question a cognitiveLevel.
4. Include a full marking guideline for EVERY question, with tick-mark rubrics.
5. Multiple-choice questions need 4 options and a zero-based correctIndex.
6. Number questions in the usual style ($numberBase.1, $numberBase.2, ...).
7. Use tables for data-response questions where useful. Give source texts inside
   the section instructions field.

Return ONE JSON object with this exact shape:
{
  "title": "${sectionSpec.title}",
  "instructions": "string, may include source text or data",
  "questions": [
    {
      "number": "$numberBase.1",
      "prompt": "string",
      "marks": 2,
      "type": "mcq | short | structured | essay | data",
      "options": ["..."],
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
JSON only. No markdown fences, no reasoning text, no prose. Output the JSON object and nothing else.''';
  }
}