import '../data/caps_data.dart';
import '../data/models.dart';
import '../data/paper_validator.dart';
import '../data/settings.dart';
import 'ai_client.dart';

/// Generates a full CAPS-shaped paper as structured JSON, then validates it
/// before anything is saved.
class ExamSetterService {
  ExamSetterService(this._client, this._settings);

  final AiClient _client;
  final AppSettings _settings;

  Future<Paper> generate({
    required SubjectSpec subject,
    required PaperSpec spec,
    String difficulty = 'Standard',
    int? year,
    String session = 'November',
    String? focusTopic,
    void Function(String status)? onStatus,
  }) async {
    onStatus?.call('Writing the paper...');
    final messages = [
      const AiMessage(
        'system',
        'You are a South African Department of Basic Education exam setter and '
        'moderator for Grade 12 CAPS. You write accurate, original, fair papers '
        'with complete marking guidelines. You answer with JSON only.',
      ),
      AiMessage('user', _setterPrompt(subject, spec, difficulty, year, session, focusTopic)),
    ];

    final raw = await _client.complete(
      model: _settings.setterModel,
      messages: messages,
      temperature: 0.75,
      maxTokens: 8192,
      jsonMode: true,
    );

    onStatus?.call('Checking the paper...');
    var paper = _parse(raw, subject, spec, difficulty, year, session);
    var result = PaperValidator.validate(paper, spec);

    var attempts = 0;
    while (!result.isValid && attempts < 2) {
      attempts++;
      onStatus?.call('Fixing mark errors (pass $attempts)...');
      final errors = result.errors.take(14).join('\n- ');
      final repair = await _client.complete(
        model: _settings.setterModel,
        messages: [
          ...messages,
          AiMessage('assistant', raw.length > 60000 ? raw.substring(0, 60000) : raw),
          AiMessage(
            'user',
            'Your paper failed validation with these errors:\n- $errors\n\n'
                'Return the COMPLETE corrected paper as one JSON object. Keep every '
                'question, fix the mark totals so they total exactly ${spec.totalMarks}, '
                'and keep the memo complete. JSON only.',
          ),
        ],
        temperature: 0.2,
        maxTokens: 8192,
        jsonMode: true,
      );
      paper = _parse(repair, subject, spec, difficulty, year, session);
      result = PaperValidator.validate(paper, spec);
    }

    if (!result.isValid) {
      throw AiException(
        'The AI paper failed validation:\n${result.errors.take(6).join('\n')}',
      );
    }

    final warnings = result.warnings;
    return paper.copyWith(
      notes: warnings.isEmpty ? null : 'Validation notes: ${warnings.join(' ')}',
    );
  }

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
JSON only. No markdown fences.''';
  }
}
