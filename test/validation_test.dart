import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:matric_mock/data/caps_data.dart';
import 'package:matric_mock/data/models.dart';
import 'package:matric_mock/data/paper_validator.dart';

QuestionItem _q({
  String id = 'q1',
  String number = '1.1',
  String prompt = 'Explain the term tourism.',
  int marks = 2,
  QuestionType type = QuestionType.shortAnswer,
  List<String> options = const [],
  int? correctIndex,
  String answer = 'The activities of people travelling away from home.',
}) {
  return QuestionItem(
    id: id,
    number: number,
    prompt: prompt,
    marks: marks,
    type: type,
    options: options,
    correctIndex: correctIndex,
    memo: MemoItem(
      answer: answer,
      rubric: const ['1 mark: correct definition'],
      cognitiveLevel: 'Knowledge',
      topic: 'Tourism sectors',
    ),
  );
}

Paper _paper({required List<PaperSection> sections, int totalMarks = 70}) {
  return Paper(
    id: 'p1',
    subjectId: 'english',
    paperNumber: 1,
    title: 'Test paper',
    year: 2026,
    session: 'November',
    difficulty: 'Standard',
    durationMinutes: 120,
    totalMarks: totalMarks,
    sections: sections,
  );
}

void main() {
  final spec = CapsData.paper('english', 1)!;

  group('JSON extraction', () {
    test('reads a plain JSON object', () {
      final map = PaperValidator.extractJson('{"title":"Paper","sections":[]}');
      expect(map['title'], 'Paper');
    });

    test('strips markdown fences and prose', () {
      const raw = '''
Here is the paper:
```json
{"title": "Mock", "sections": []}
```
Good luck.''';
      final map = PaperValidator.extractJson(raw);
      expect(map['title'], 'Mock');
    });

    test('throws when there is no JSON', () {
      expect(() => PaperValidator.extractJson('Sorry, I cannot do that.'),
          throwsA(isA<FormatException>()));
    });

    test('throws when JSON is not an object', () {
      expect(() => PaperValidator.extractJson('[1,2,3]'), throwsA(isA<FormatException>()));
    });
  });

  group('Validation', () {
    test('accepts a paper with the right total and complete memo', () {
      final paper = _paper(sections: [
        PaperSection(
          id: 's1',
          title: 'Section A',
          instructions: '',
          questions: [
            _q(id: 'q1', marks: 2),
            _q(id: 'q2', number: '1.2', prompt: 'Name two sectors.', marks: 2),
            _q(
              id: 'q3',
              number: '1.3',
              prompt: 'Choose the correct answer.',
              marks: 2,
              type: QuestionType.mcq,
              options: const ['A', 'B', 'C', 'D'],
              correctIndex: 2,
            ),
            _q(id: 'q4', number: '1.4', prompt: 'Describe one sector in detail.', marks: 64),
          ],
        ),
      ]);
      final result = PaperValidator.validate(paper, spec);
      expect(result.errors, isEmpty);
      expect(result.computedMarks, 70);
    });

    test('detects a mark total mismatch', () {
      final paper = _paper(sections: [
        PaperSection(id: 's1', title: 'Section A', instructions: '', questions: [
          _q(marks: 30),
        ]),
      ]);
      final result = PaperValidator.validate(paper, spec);
      expect(result.isValid, isFalse);
      expect(result.errors.join(' '), contains('Marks total 30'));
      expect(result.computedMarks, 30);
    });

    test('detects a missing MCQ correct index and options', () {
      final paper = _paper(sections: [
        PaperSection(id: 's1', title: 'Section A', instructions: '', questions: [
          _q(marks: 70, type: QuestionType.mcq),
        ]),
      ]);
      final result = PaperValidator.validate(paper, spec);
      final joined = result.errors.join(' ');
      expect(joined, contains('fewer than 2 options'));
      expect(joined, contains('no correct option index'));
    });

    test('detects missing memo and rubric issues', () {
      final paper = _paper(sections: [
        PaperSection(id: 's1', title: 'Section A', instructions: '', questions: [
          QuestionItem(
            id: 'q1',
            number: '1.1',
            prompt: 'Give a definition.',
            marks: 70,
            type: QuestionType.shortAnswer,
            memo: const MemoItem(answer: '', rubric: []),
          ),
        ]),
      ]);
      final result = PaperValidator.validate(paper, spec);
      expect(result.errors.join(' '), contains('no memo answer'));
      expect(result.warnings.join(' '), contains('tick-list rubric'));
    });

    test('detects duplicate questions', () {
      final paper = _paper(sections: [
        PaperSection(id: 's1', title: 'Section A', instructions: '', questions: [
          _q(id: 'q1', marks: 35),
          _q(id: 'q2', number: '1.2', marks: 35),
        ]),
      ]);
      final result = PaperValidator.validate(paper, spec);
      expect(result.errors.join(' '), contains('duplicates another question'));
    });

    test('warns about a single cognitive level', () {
      final paper = _paper(sections: [
        PaperSection(id: 's1', title: 'Section A', instructions: '', questions: [
          _q(marks: 70),
        ]),
      ]);
      final result = PaperValidator.validate(paper, spec);
      expect(result.warnings.join(' '), contains('same cognitive level'));
    });

    test('converts AI JSON into a paper with official totals', () {
      final json = <String, dynamic>{
        'title': 'AI Paper',
        'durationMinutes': 90,
        'totalMarks': 999,
        'sections': [
          {
            'title': 'Section A',
            'instructions': 'Read the text.',
            'questions': [
              {
                'number': '1.1',
                'prompt': 'What is meant by the term?',
                'marks': 70,
                'type': 'short',
                'memo': {
                  'answer': 'The definition.',
                  'rubric': ['1 mark: definition'],
                  'cognitiveLevel': 'Knowledge',
                  'topic': 'Comprehension',
                },
              },
            ],
          },
        ],
      };
      final paper = PaperValidator.toPaper(json, spec, 'english', difficulty: 'Easy');
      expect(paper.durationMinutes, 120);
      expect(paper.totalMarks, 70);
      expect(paper.difficulty, 'Easy');
      expect(paper.status, 'draft');
      expect(paper.sections.first.questions.first.memo.topic, 'Comprehension');
    });

    test('paper JSON round trip keeps moderation and flags', () {
      final paper = _paper(totalMarks: 70, sections: [
        PaperSection(id: 's1', title: 'Section A', instructions: '', questions: [
          _q(marks: 70),
        ]),
      ]);
      final withReport = paper.copyWith(
        status: 'approved',
        moderation: ModerationReport(
          score: 88,
          approved: true,
          summary: 'Good paper.',
          issues: const [
            ModerationIssue(
                severity: 'minor', category: 'Language', detail: 'Typo', suggestion: 'Fix'),
          ],
          model: 'test-model',
          createdAtMs: 1,
        ),
      );
      final decoded = Paper.decode(withReport.encode());
      expect(decoded.status, 'approved');
      expect(decoded.moderation?.score, 88);
      expect(decoded.moderation?.issues.first.severity, 'minor');
      expect(jsonDecode(decoded.encode())['sections'], isA<List>());
    });
  });
}
