import 'dart:convert';

import 'caps_data.dart';
import 'models.dart';

class ValidationIssue {
  const ValidationIssue(this.message, {this.fatal = true, this.field = ''});

  final String message;
  final bool fatal;
  final String field;

  @override
  String toString() => message;
}

class ValidationResult {
  ValidationResult(this.issues, this.computedMarks);

  final List<ValidationIssue> issues;
  final int computedMarks;

  bool get isValid => !issues.any((i) => i.fatal);
  List<String> get errors => issues.where((i) => i.fatal).map((i) => i.message).toList();
  List<String> get warnings => issues.where((i) => !i.fatal).map((i) => i.message).toList();
}

/// Extracts and validates a paper from model output.
class PaperValidator {
  PaperValidator._();

  /// Pulls a JSON object out of a model response, tolerating code fences
  /// and leading or trailing prose.
  static Map<String, dynamic> extractJson(String raw) {
    var text = raw.trim();

    // Strip a single markdown code fence if present, keeping whatever is inside.
    if (text.contains('```')) {
      final fence = RegExp(r'```(?:json)?', caseSensitive: false);
      final matches = fence.allMatches(text).toList();
      if (matches.isNotEmpty) {
        final start = matches.first.end;
        final end = matches.length > 1 ? matches[1].start : text.length;
        text = text.substring(start, end).trim();
      }
    }

    // Find the first '{' and its matching '}'. This extracts one complete
    // JSON object even when it is wrapped in fences or surrounded by prose.
    final firstBrace = text.indexOf('{');
    if (firstBrace < 0) {
      throw const FormatException('No JSON object found in the model response.');
    }
    var depth = 0;
    var inString = false;
    var escaped = false;
    int? end;
    for (var j = firstBrace; j < text.length; j++) {
      final ch = text[j];
      if (inString) {
        if (escaped) {
          escaped = false;
        } else if (ch == r'\') {
          escaped = true;
        } else if (ch == '"') {
          inString = false;
        }
        continue;
      }
      if (ch == '"') {
        inString = true;
      } else if (ch == '{') {
        depth++;
      } else if (ch == '}') {
        depth--;
        if (depth == 0) {
          end = j;
          break;
        }
      }
    }
    if (end == null) {
      throw const FormatException('No JSON object found in the model response.');
    }
    final decoded = jsonDecode(text.substring(firstBrace, end + 1));
    if (decoded is! Map) {
      throw const FormatException('The model response is not a JSON object.');
    }
    return decoded.cast<String, dynamic>();
  }

  static ValidationResult validate(Paper paper, PaperSpec spec) {
    final issues = <ValidationIssue>[];

    if (paper.sections.isEmpty) {
      issues.add(const ValidationIssue('The paper has no sections.', field: 'sections'));
    }
    if (paper.sections.length < 2) {
      issues.add(const ValidationIssue(
        'The paper has only one section. CAPS requires separate sections.',
        fatal: false,
        field: 'sections',
      ));
    }

    final seen = <String>[];
    final formatRules = CapsData.paperFormatRules(paper.subjectId, paper.paperNumber);
    for (final section in paper.sections) {
      if (section.questions.isEmpty) {
        issues.add(ValidationIssue(
          'Section "${section.title}" has no questions.',
          field: 'sections',
        ));
      }
      for (final q in section.questions) {
        final label = 'Question ${q.number}';
        if (q.prompt.trim().isEmpty) {
          issues.add(ValidationIssue('$label has no question text.', field: 'prompt'));
        }
        if (q.marks < 1) {
          issues.add(ValidationIssue('$label has invalid marks (${q.marks}).', field: 'marks'));
        }
        if (q.memo.answer.trim().isEmpty) {
          issues.add(ValidationIssue('$label has no memo answer.', field: 'memo'));
        }
        if (q.type == QuestionType.mcq) {
          if (q.options.length < 2) {
            issues.add(ValidationIssue('$label is multiple choice but has fewer than 2 options.',
                field: 'options'));
          }
          if (q.correctIndex == null) {
            issues.add(ValidationIssue('$label has no correct option index.', field: 'correctIndex'));
          }
        }
        if (formatRules != null) {
          if (formatRules.bannedTypes.contains(q.type)) {
            issues.add(ValidationIssue(
              '$label uses ${questionTypeLabel(q.type)}, which is not allowed for this paper.',
              field: 'type',
            ));
          } else if (formatRules.allowedTypes.isNotEmpty &&
              !formatRules.allowedTypes.contains(q.type)) {
            issues.add(ValidationIssue(
              '$label uses ${questionTypeLabel(q.type)}, which is not allowed for this paper.',
              field: 'type',
            ));
          }
          if (formatRules.bannedFormats.contains('table') &&
              q.table != null &&
              q.table!.isNotEmpty) {
            issues.add(ValidationIssue(
              '$label uses a table, which is not allowed for this paper.',
              field: 'table',
            ));
          }
          if (formatRules.bannedFormats.contains('matching') &&
              q.prompt.toLowerCase().contains('match')) {
            issues.add(ValidationIssue(
              '$label uses matching columns, which is not allowed for this paper.',
              field: 'prompt',
            ));
          }
        }
        if (q.type == QuestionType.essay && q.marks < 10) {
          issues.add(ValidationIssue(
            '$label is an essay worth only ${q.marks} marks. Essays usually carry 25-50 marks.',
            fatal: false,
            field: 'marks',
          ));
        }
        if (q.memo.rubric.isEmpty) {
          issues.add(ValidationIssue(
            '$label has no tick-list rubric in the memo.',
            fatal: false,
            field: 'memo',
          ));
        }
        final normalised = q.prompt.trim().toLowerCase().replaceAll(RegExp(r'[^a-z0-9 ]'), '');
        if (normalised.isNotEmpty && seen.contains(normalised)) {
          issues.add(ValidationIssue('$label duplicates another question.', field: 'prompt'));
        }
        seen.add(normalised);
      }
    }

    final computed = paper.sections.fold<int>(0, (sum, s) => sum + s.marks);
    if (computed != spec.totalMarks) {
      issues.add(ValidationIssue(
        'Marks total $computed but ${spec.label} must total ${spec.totalMarks}.',
        field: 'totalMarks',
      ));
    }

    if (!paper.sections.any((s) => s.questions.any((q) => q.type == QuestionType.essay)) &&
        (paper.subjectId == 'english' && paper.paperNumber != 1)) {
      issues.add(ValidationIssue(
        'This paper should contain at least one essay question.',
        fatal: false,
        field: 'sections',
      ));
    }

    final levelSpread = paper.cognitiveSpread.keys;
    if (levelSpread.length < 2) {
      issues.add(ValidationIssue(
        'All questions have the same cognitive level. CAPS needs a spread of levels.',
        fatal: false,
        field: 'cognitiveLevel',
      ));
    }

    return ValidationResult(issues, computed);
  }

  /// Builds a Paper from a validated JSON map, forcing the official subject,
  /// paper number, duration and mark total.
  static Paper toPaper(Map<String, dynamic> json, PaperSpec spec, String subjectId,
      {String difficulty = 'Standard', int? year, String? session}) {
    final sections = <PaperSection>[];
    final rawSections = json['sections'];
    if (rawSections is List) {
      for (var i = 0; i < rawSections.length; i++) {
        final raw = rawSections[i];
        if (raw is Map) {
          sections.add(PaperSection.fromJson(raw.cast<String, dynamic>(), index: i));
        }
      }
    }
    return Paper(
      id: 'ai-${DateTime.now().microsecondsSinceEpoch}',
      subjectId: subjectId,
      paperNumber: spec.number,
      title: (json['title'] ?? '${CapsData.subjectName(subjectId)} ${spec.label}').toString(),
      year: year ?? DateTime.now().year,
      session: session ?? 'November',
      difficulty: difficulty,
      durationMinutes: spec.durationMinutes,
      totalMarks: spec.totalMarks,
      sections: sections,
      status: 'draft',
      createdAtMs: DateTime.now().millisecondsSinceEpoch,
      notes: json['notes']?.toString(),
    );
  }
}
