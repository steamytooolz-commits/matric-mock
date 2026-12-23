import 'package:flutter_test/flutter_test.dart';
import 'package:matric_mock/data/caps_data.dart';
import 'package:matric_mock/data/models.dart';
import 'package:matric_mock/data/paper_validator.dart';
import 'package:matric_mock/data/sample_papers.dart';

void main() {
  group('CAPS paper structures', () {
    test('English Home Language uses the official values', () {
      final subject = CapsData.subjectOrThrow('english');
      final p1 = subject.paper(1)!;
      final p2 = subject.paper(2)!;
      final p3 = subject.paper(3)!;

      expect(p1.totalMarks, 70);
      expect(p1.durationMinutes, 120);
      expect(p1.sections.map((s) => s.marks).toList(), [30, 10, 30]);

      expect(p2.totalMarks, 80);
      expect(p2.durationMinutes, 150);
      expect(p2.sections.map((s) => s.marks).toList(), [30, 25, 25]);

      expect(p3.totalMarks, 100);
      expect(p3.durationMinutes, 180);
      expect(p3.sections.map((s) => s.marks).toList(), [50, 50]);
    });

    test('Mathematical Literacy papers are 150 marks and 3 hours', () {
      final subject = CapsData.subjectOrThrow('maths_lit');
      for (final paper in subject.papers) {
        expect(paper.totalMarks, 150);
        expect(paper.durationMinutes, 180);
        expect(paper.sections.map((s) => s.marks).toList(), [30, 40, 40, 40]);
      }
    });

    test('Tourism and Consumer Studies follow the single 200-mark written paper', () {
      final tourism = CapsData.subjectOrThrow('tourism');
      expect(tourism.papers.length, 2);
      expect(tourism.paper(1)!.totalMarks, 200);
      expect(tourism.paper(1)!.durationMinutes, 180);
      expect(tourism.paper(1)!.sections.map((s) => s.marks).toList(), [40, 50, 50, 30, 30]);
      expect(tourism.paper(2)!.isPractical, isTrue);

      final consumer = CapsData.subjectOrThrow('consumer');
      expect(consumer.paper(1)!.totalMarks, 200);
      expect(consumer.paper(1)!.durationMinutes, 180);
      expect(
        consumer.paper(1)!.sections.map((s) => s.marks).toList(),
        [40, 40, 40, 20, 20, 40],
      );
      expect(consumer.paper(2)!.isPractical, isTrue);
      expect(consumer.paper(2)!.totalMarks, 100);
    });

    test('every section spec adds up to its paper total', () {
      for (final subject in CapsData.subjects) {
        for (final paper in subject.papers) {
          final sum = paper.sections.fold<int>(0, (total, s) => total + s.marks);
          expect(sum, paper.totalMarks, reason: '${subject.id} ${paper.label}');
        }
      }
    });
  });

  group('Built-in sample papers', () {
    final samples = buildSamplePapers();

    test('there is one sample per subject', () {
      final subjects = samples.map((p) => p.subjectId).toSet();
      expect(subjects, {'english', 'maths_lit', 'tourism', 'consumer'});
    });

    for (final paper in buildSamplePapers()) {
      test('${paper.id} matches its CAPS spec and validates', () {
        final spec = CapsData.paper(paper.subjectId, paper.paperNumber)!;
        expect(paper.totalMarks, spec.totalMarks);
        expect(paper.durationMinutes, spec.durationMinutes);
        expect(paper.computedMarks, spec.totalMarks);
        expect(paper.sections.length, spec.sections.length);

        // section marks follow the official structure
        for (var i = 0; i < spec.sections.length; i++) {
          expect(paper.sections[i].marks, spec.sections[i].marks,
              reason: spec.sections[i].title);
        }

        final result = PaperValidator.validate(paper, spec);
        expect(result.errors, isEmpty, reason: result.errors.join('; '));
        expect(result.computedMarks, spec.totalMarks);

        for (final q in paper.allQuestions) {
          expect(q.marks, greaterThan(0));
          expect(q.memo.answer.trim(), isNotEmpty, reason: 'Q${q.number} needs a memo');
          expect(q.memo.rubric, isNotEmpty, reason: 'Q${q.number} needs tick marks');
          if (q.type == QuestionType.mcq) {
            expect(q.options.length, greaterThanOrEqualTo(2));
            expect(q.correctIndex, isNotNull);
            expect(q.correctIndex, lessThan(q.options.length));
          }
        }
      });
    }

    test('all papers total 620 marks across the four built-in papers', () {
      final total = samples.fold<int>(0, (sum, p) => sum + p.computedMarks);
      expect(total, 70 + 150 + 200 + 200);
    });

    test('sample papers survive a JSON round trip', () {
      final paper = buildSamplePapers().first;
      final decoded = Paper.decode(paper.encode());
      expect(decoded.totalMarks, paper.totalMarks);
      expect(decoded.sections.length, paper.sections.length);
      expect(decoded.questionCount, paper.questionCount);
      expect(decoded.allQuestions.first.memo.answer, paper.allQuestions.first.memo.answer);
    });
  });
}
