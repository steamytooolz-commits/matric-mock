import 'package:flutter_test/flutter_test.dart';
import 'package:matric_mock/data/caps_data.dart';
import 'package:matric_mock/data/models.dart';
import 'package:matric_mock/data/paper_validator.dart';

QuestionItem _q(String number, QuestionType type, {int marks = 2}) {
  return QuestionItem(
    id: number,
    number: number,
    prompt: 'Question $number',
    marks: marks,
    type: type,
    memo: const MemoItem(answer: 'Answer', rubric: ['1 mark']),
  );
}

void main() {
  test('English P1 rejects a multiple-choice question', () {
    final spec = CapsData.paper('english', 1)!;
    final paper = Paper(
      id: 'p',
      subjectId: 'english',
      paperNumber: 1,
      title: 'Test',
      year: 2026,
      session: 'November',
      difficulty: 'Standard',
      durationMinutes: 120,
      totalMarks: 70,
      sections: [
        PaperSection(
          id: 's',
          title: 'Section A',
          instructions: '',
          questions: [_q('1.1', QuestionType.mcq, marks: 70)],
        ),
      ],
    );
    final result = PaperValidator.validate(paper, spec);
    expect(result.isValid, isFalse);
    expect(result.errors.join(' '), contains('not allowed for this paper'));
  });

  test('English P1 rejects a table question', () {
    final spec = CapsData.paper('english', 1)!;
    final paper = Paper(
      id: 'p',
      subjectId: 'english',
      paperNumber: 1,
      title: 'Test',
      year: 2026,
      session: 'November',
      difficulty: 'Standard',
      durationMinutes: 120,
      totalMarks: 70,
      sections: [
        PaperSection(
          id: 's',
          title: 'Section A',
          instructions: '',
          questions: [
            QuestionItem(
              id: '1.1',
              number: '1.1',
              prompt: 'Question',
              marks: 70,
              type: QuestionType.shortAnswer,
              table: const [
                ['A', 'B'],
                ['1', '2'],
              ],
              memo: const MemoItem(answer: 'Answer', rubric: ['1 mark']),
            ),
          ],
        ),
      ],
    );
    final result = PaperValidator.validate(paper, spec);
    expect(result.isValid, isFalse);
    expect(result.errors.join(' '), contains('table'));
  });

  test('PaperFormatRules exposes banned types for English P1', () {
    final rules = CapsData.paperFormatRules('english', 1)!;
    expect(rules.bannedTypes, contains(QuestionType.mcq));
    expect(rules.bannedFormats, contains('table'));
  });
}
