import '../data/caps_data.dart';
import '../data/models.dart';
import '../data/paper_validator.dart';
import '../data/settings.dart';
import 'ai_client.dart';
import 'web_search.dart';
import 'prompts.dart';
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
/// The run works to the tracker's time budget. The paper is written one section
/// at a time so that a single long answer cannot run out of output space. When
/// a section is cut off by the output limit it is retried before the next
/// section is started.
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

    // If the budget ran out while the first section was streaming, keep the
    // complete sections that did arrive instead of throwing them away.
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
            AiMessage('system', ExamPrompts.setterSystemPrompt(subject, spec)),
            AiMessage(
              'user',
              'Here is the COMPLETE current paper and memo text:\n\n'
                  '${ExamPrompts.paperFullText(paper)}\n\n'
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
          webSearch: _settings.webSearchEnabled,
          webSearchClient: webSearchClientFor(_settings.webSearchProvider.name),
          onWebSearch: t?.noteWebSearch,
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

  /// Generates a short practice paper that uses ONLY the chosen topics. It uses
  /// the same setter, format rules, validator and CAPS paper context as a
  /// normal paper, but the mark total is the questions' own total.
  Future<SetterOutcome> generatePractice({
    required SubjectSpec subject,
    required PaperSpec spec,
    required List<String> topics,
    int targetMarks = 30,
    String difficulty = 'Standard',
    int? year,
    ThinkingTracker? tracker,
    void Function(String status)? onStatus,
  }) async {
    final cleanTopics = topics
        .map((t) => t.trim())
        .where((t) => t.isNotEmpty)
        .toList();
    if (cleanTopics.isEmpty) {
      throw AiException('Choose at least one topic for the practice paper.');
    }
    final t = tracker;
    t?.reset();
    if (t != null && t.expired) {
      throw AiException('The time budget ran out before the request started.');
    }
    t?.setStage(GenStage.planning,
        note: 'Short practice on ${cleanTopics.join(', ')} ($targetMarks marks)');
    onStatus?.call('Planning the practice paper...');

    final systemPrompt = ExamPrompts.practiceSetterSystemPrompt(subject, spec);
    final userPrompt = ExamPrompts.practiceSetterUserPrompt(
      subject: subject,
      spec: spec,
      topics: cleanTopics,
      targetMarks: targetMarks,
      difficulty: difficulty,
      year: year,
    );
    final messages = <AiMessage>[
      AiMessage('system', systemPrompt),
      AiMessage('user', userPrompt),
    ];

    final allowed = cleanTopics.map((e) => e.toLowerCase()).toSet();
    var lastErrors = const <String>[];
    var lastRaw = '';
    for (var attempt = 0; attempt < 3; attempt++) {
      if (t != null && t.expired) break;
      if (attempt == 0) {
        t?.setStage(GenStage.writing, note: 'Writing questions on ${cleanTopics.join(', ')}');
        onStatus?.call('Writing the practice paper...');
      } else {
        t?.countAttempt();
        t?.setStage(GenStage.fixing, note: 'Repair pass $attempt of 2');
        onStatus?.call('Fixing the practice paper (pass $attempt)...');
        t?.noteRepair('Practice repair pass $attempt: ${lastErrors.take(3).join('; ')}');
      }
      t?.countRequest();
      AiResult raw;
      try {
        raw = await _client.stream(
          model: _settings.setterModel,
          messages: attempt == 0
              ? messages
              : [
                  ...messages,
                  AiMessage('assistant', _clampForHistory(lastRaw)),
                  AiMessage(
                    'user',
                    'Your previous answer failed these checks:\n- ${lastErrors.join('\n- ')}\n\n'
                        'Return the COMPLETE corrected short practice paper as ONE JSON '
                        'object in the same shape. Use ONLY these topics: '
                        '${cleanTopics.join(', ')}. The marks must add up to exactly '
                        '$targetMarks. JSON only.',
                  ),
                ],
          temperature: attempt == 0 ? 0.75 : 0.2,
          maxTokens: _sectionMaxTokens,
          jsonMode: true,
          timeout: _timeoutFor(t),
          shouldStop: () => t?.expired ?? false,
          onText: t?.pushText,
          onReasoning: t?.pushReasoning,
          onUsage: (prompt, completion) =>
              t?.addUsage(prompt: prompt, completion: completion),
          onRetry: (attempt, reason) => t?.noteRetry(reason),
          webSearch: _settings.webSearchEnabled,
          webSearchClient: webSearchClientFor(_settings.webSearchProvider.name),
          onWebSearch: t?.noteWebSearch,
        );
      } on AiException catch (e) {
        t?.noteRepair('Practice request failed: ${e.message}');
        lastErrors = [e.message];
        continue;
      }
      final text = raw.text.isNotEmpty ? raw.text : raw.reasoning;
      lastRaw = text;
      if (text.trim().isEmpty) {
        lastErrors = ['The model returned no text.'];
        continue;
      }

      final parsed = _parsePractice(raw);
      if (parsed == null || parsed.isEmpty) {
        lastErrors = ['The practice paper could not be read or had no on-topic questions.'];
        continue;
      }

      // Keep only questions on the chosen topics, so the paper is always on-topic.
      final onTopic = parsed.where((q) {
        final topic = q.memo.topic.trim().toLowerCase();
        return allowed.contains(topic);
      }).toList();
      if (onTopic.isEmpty) {
        lastErrors = [
          'No question used one of the chosen topics: ${cleanTopics.join(', ')}.',
        ];
        continue;
      }

      final stamp = DateTime.now();
      final baseId = 'practice-ai-${stamp.microsecondsSinceEpoch}';
      final renumbered = <QuestionItem>[];
      for (var i = 0; i < onTopic.length; i++) {
        final q = onTopic[i];
        renumbered.add(QuestionItem(
          id: '$baseId-q${i + 1}',
          number: '1.${i + 1}',
          prompt: q.prompt,
          marks: q.marks,
          type: q.type,
          memo: q.memo,
          options: q.options,
          correctIndex: q.correctIndex,
          table: q.table,
          imageAsset: q.imageAsset,
          timeGuideSeconds: q.timeGuideSeconds,
          sourceMemoText: q.sourceMemoText,
        ));
      }
      final total = renumbered.fold<int>(0, (sum, q) => sum + q.marks);
      final topicLabel = cleanTopics.join(', ');
      final paper = Paper(
        id: baseId,
        subjectId: subject.id,
        paperNumber: spec.number,
        title: '${subject.shortName} practice: $topicLabel',
        year: year ?? stamp.year,
        session: 'Practice',
        difficulty: 'Practice',
        durationMinutes: (total * 1.5).round().clamp(10, 180),
        totalMarks: total,
        sections: [
          PaperSection(
            id: '$baseId-section',
            title: 'Practice: $topicLabel',
            instructions: 'Short practice paper on the chosen topics only. Answer all questions.',
            questions: renumbered,
          ),
        ],
        status: 'draft',
        notes: 'Short practice paper on: $topicLabel. Difficulty: $difficulty.',
        createdAtMs: stamp.millisecondsSinceEpoch,
      );
      final result = PaperValidator.validatePractice(paper, spec, onlyTopics: cleanTopics);
      if (!result.isValid) {
        lastErrors = result.errors.take(14).toList();
        continue;
      }

      t?.setStage(GenStage.checkingMarks, note: 'Totals, memo and format checks');
      t?.addCheck(GenCheck(
        name: 'Practice paper checks',
        kind: 'structure',
        passed: true,
        detail: '${paper.computedMarks} marks, ${renumbered.length} questions on only: '
            '${cleanTopics.join(', ')}',
      ));
      final finished = '${paper.computedMarks} marks in ${paper.sections.length} section';
      t?.finish(
        status: GenerationStatus.complete,
        summary: 'Short practice paper written and checked: $finished on $topicLabel.',
        paperId: paper.id,
      );
      t?.paperId = paper.id;
      return SetterOutcome(
        paper: paper.copyWith(
          status: 'approved',
          notes: 'Short practice paper on: $topicLabel. Difficulty: $difficulty.',
        ),
        complete: true,
        note: 'Practice paper saved.',
        finishedSections: [finished],
      );
    }

    final message = 'The practice paper could not be finished: '
        '${lastErrors.isEmpty ? 'the time budget ran out.' : lastErrors.take(2).join(' ')}';
    t?.finish(
      status: t.expired ? GenerationStatus.stopped : GenerationStatus.failed,
      summary: 'No practice paper was saved.',
      error: message,
    );
    throw AiException(message);
  }

  String _clampForHistory(String text) {
    if (text.length <= 60000) return text;
    return text.substring(0, 60000);
  }

  List<QuestionItem>? _parsePractice(AiResult raw) {
    final text = raw.text.isNotEmpty ? raw.text : raw.reasoning;
    if (text.trim().isEmpty) return null;
    try {
      final json = PaperValidator.extractJson(text);
      final questions = <QuestionItem>[];
      final rawQuestions = json['questions'];
      if (rawQuestions is List) {
        for (var i = 0; i < rawQuestions.length; i++) {
          final q = rawQuestions[i];
          if (q is Map) {
            questions.add(QuestionItem.fromJson(q.cast<String, dynamic>(), index: i, prefix: 'pq'));
          }
        }
      } else if (json['sections'] is List) {
        for (final rawSection in (json['sections'] as List)) {
          if (rawSection is! Map) continue;
          final section = PaperSection.fromJson(rawSection.cast<String, dynamic>());
          questions.addAll(section.questions);
        }
      }
      return questions;
    } catch (_) {
      return null;
    }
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
      AiMessage('system', ExamPrompts.setterSystemPrompt(subject, spec)),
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
          webSearch: _settings.webSearchEnabled,
          webSearchClient: webSearchClientFor(_settings.webSearchProvider.name),
          onWebSearch: t?.noteWebSearch,
        );
      } on AiException catch (e) {
        t?.noteRepair('Section request failed: ${e.message}');
        continue;
      }

      _lastRawText = raw.text.isNotEmpty ? raw.text : raw.reasoning;

      var parsed = _parseSectionsFromResult(raw, subject, spec, sectionSpec, sectionIndex, difficulty, year, session);
      var formatErrors = parsed.isEmpty ? const <String>[] : _formatErrors(parsed, subject, spec);
      if (parsed.isNotEmpty && formatErrors.isEmpty) {
        return parsed;
      }
      if (formatErrors.isNotEmpty) {
        t?.noteRepair('Banned question type or format: ${formatErrors.join('; ')}');
      }

      // Repair pass for unreadable JSON.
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
            AiMessage(
              'user',
              formatErrors.isEmpty
                  ? 'Your previous answer could not be read as JSON. Return the COMPLETE '
                      'section as one JSON object only. No reasoning, no markdown '
                      'fences, no prose. Keep the mark total exact.'
                  : 'Your previous answer used question types or formats that are not '
                      'allowed for this paper. Fix these exact errors:\n- ${formatErrors.join('\n- ')}\n'
                      'Return the COMPLETE section as one JSON object only, using only '
                      'allowed question types and formats. No reasoning, no markdown '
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
          webSearch: _settings.webSearchEnabled,
          webSearchClient: webSearchClientFor(_settings.webSearchProvider.name),
          onWebSearch: t?.noteWebSearch,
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

    // Single section object.
    try {
      final section = _parseSection(text, sectionSpec, sectionIndex);
      return [section];
    } catch (_) {}

    // Whole paper object: accept any complete sections it carries.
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

    // Salvage complete sections from a cut-off answer.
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

  List<String> _formatErrors(List<PaperSection> sections, SubjectSpec subject, PaperSpec spec) {
    final rules = CapsData.paperFormatRules(subject.id, spec.number);
    if (rules == null) return const [];
    final errors = <String>[];
    for (final section in sections) {
      for (final q in section.questions) {
        if (rules.bannedTypes.contains(q.type) ||
            (rules.allowedTypes.isNotEmpty && !rules.allowedTypes.contains(q.type))) {
          errors.add('Question ${q.number} uses ${questionTypeLabel(q.type)}, which is not allowed for this paper.');
        }
        if (rules.bannedFormats.contains('table') && q.table != null && q.table!.isNotEmpty) {
          errors.add('Question ${q.number} uses a table, which is not allowed for this paper.');
        }
        if (rules.bannedFormats.contains('matching') && q.prompt.toLowerCase().contains('match')) {
          errors.add('Question ${q.number} uses matching columns, which is not allowed for this paper.');
        }
      }
    }
    return errors;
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
    return ExamPrompts.setterSectionPrompt(
      subject: subject,
      spec: spec,
      sectionSpec: sectionSpec,
      sectionIndex: sectionIndex,
      difficulty: difficulty,
      year: year,
      session: session,
      focusTopic: focusTopic,
    );
  }
}
