import '../data/caps_data.dart';
import '../data/models.dart';
import '../data/paper_validator.dart';
import '../data/settings.dart';
import 'ai_client.dart';

/// The Reviewer/Moderator role: checks a generated paper, scores it and returns
/// a report. A paper is only "approved" after a passing review.
class ReviewerService {
  ReviewerService(this._client, this._settings);

  final AiClient _client;
  final AppSettings _settings;

  Future<ModerationReport> review(Paper paper, PaperSpec spec) async {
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

    final model = _settings.reviewerModel;
    var score = 0;
    var approved = false;
    var summary = '';
    final aiIssues = <ModerationIssue>[];

    try {
      final raw = await _client.complete(
        model: model,
        messages: [
          const AiMessage(
            'system',
            'You are a South African Grade 12 exam moderator (internal moderator). '
            'You check papers against CAPS and DBE standards. Answer with JSON only.',
          ),
          AiMessage('user', _prompt(paper, spec)),
        ],
        temperature: 0.2,
        maxTokens: 3000,
        jsonMode: true,
      );
      final json = PaperValidator.extractJson(raw);
      score = (json['score'] is num) ? (json['score'] as num).round().clamp(0, 100) : 0;
      approved = json['approved'] == true;
      summary = (json['summary'] ?? '').toString();
      final issues = json['issues'];
      if (issues is List) {
        for (final rawIssue in issues.whereType<Map>()) {
          aiIssues.add(ModerationIssue.fromJson(rawIssue.cast<String, dynamic>()));
        }
      }
    } on AiException catch (e) {
      summary = 'AI moderation failed: ${e.message} Local checks are still shown.';
      score = local.errors.isEmpty ? 60 : 30;
      approved = false;
    }

    final allIssues = [...localIssues, ...aiIssues];
    final hasCritical = allIssues.any((i) => i.severity.toLowerCase() == 'critical');
    final hasMajor = allIssues.any((i) => i.severity.toLowerCase() == 'major');
    approved = approved && !hasCritical && !local.errors.isNotEmpty && score >= 70;
    if (hasCritical) score = score.clamp(0, 55);
    if (hasMajor) score = score.clamp(0, 79);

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
    final raw = await _client.complete(
      model: _settings.setterModel,
      messages: [
        const AiMessage(
          'system',
          'You are a South African Grade 12 exam setter. You fix papers exactly as '
              'the moderator asks. Answer with JSON only.',
        ),
        AiMessage(
          'user',
          'Here is the current paper JSON:\n\n${paper.encode()}\n\n'
              'The moderator found these issues:\n$issues\n\n'
              'Return the COMPLETE corrected paper as one JSON object. Keep the same '
              'sections and question numbering, keep the total at exactly ${spec.totalMarks} '
              'marks, and improve the memo where needed. JSON only.',
        ),
      ],
      temperature: 0.2,
      maxTokens: 8192,
      jsonMode: true,
    );
    final json = PaperValidator.extractJson(raw);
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
JSON only.''';
  }
}
