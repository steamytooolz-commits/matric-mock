import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

import '../ai/thinking.dart';
import '../core/utils.dart';
import '../data/caps_data.dart';
import '../data/coach_models.dart';
import '../data/models.dart';
import 'gamification.dart';
import 'spaced_repetition.dart';

/// Builds professional PDF documents and opens the Android share sheet.
class PdfService {
  static const _ink = PdfColor.fromInt(0xFF111827);
  static const _muted = PdfColor.fromInt(0xFF6B7280);
  static const _line = PdfColor.fromInt(0xFFD1D5DB);
  static const _accent = PdfColor.fromInt(0xFF1D4ED8);
  static const _soft = PdfColor.fromInt(0xFFF3F4F6);

  Future<Directory> _dir() async {
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory('${docs.path}/matric_mock_pdfs');
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  String _safe(String name) =>
      name.replaceAll(RegExp(r'[^A-Za-z0-9 _-]'), '').replaceAll(RegExp(r'\s+'), '_');

  Future<File> _save(pw.Document doc, String name) async {
    final dir = await _dir();
    final file = File('${dir.path}/${_safe(name)}.pdf');
    await file.writeAsBytes(await doc.save(), flush: true);
    return file;
  }

  Future<void> share(
    File file, {
    String? subject,
    String mimeType = 'application/pdf',
  }) async {
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: mimeType)],
        subject: subject ?? file.uri.pathSegments.last,
        text: 'Made with Matric Mock',
      ),
    );
  }

  pw.ThemeData get _theme => pw.ThemeData.withFont();
  pw.Document _newDoc() => pw.Document(theme: _theme);

  String _t(String value) {
    const map = {
      '\u2018': "'",
      '\u2019': "'",
      '\u201C': '"',
      '\u201D': '"',
      '\u2013': '-',
      '\u2014': '-',
      '\u2026': '...',
      '\u00A0': ' ',
      '\u2022': '-',
    };
    var out = value;
    map.forEach((k, v) => out = out.replaceAll(k, v));
    return out;
  }

  pw.Widget _header(SubjectSpec subject, Paper paper) => pw.Container(
        padding: const pw.EdgeInsets.only(bottom: 8),
        decoration: const pw.BoxDecoration(
          border: pw.Border(bottom: pw.BorderSide(color: _line, width: 0.7)),
        ),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text('MATRIC MOCK',
                style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold, color: _accent)),
            pw.Text('${subject.name} - ${paper.paperNumber == 1 ? 'Paper 1' : 'Paper 2'}',
                style: const pw.TextStyle(fontSize: 8.5, color: _muted)),
          ],
        ),
      );

  pw.Widget _footer(pw.Context context) => pw.Container(
        padding: const pw.EdgeInsets.only(top: 6),
        decoration: const pw.BoxDecoration(
          border: pw.Border(top: pw.BorderSide(color: _line, width: 0.7)),
        ),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text('Matric Mock - practice paper, not a DBE document',
                style: const pw.TextStyle(fontSize: 7.5, color: _muted)),
            pw.Text('Page ${context.pageNumber} of ${context.pagesCount}',
                style: const pw.TextStyle(fontSize: 7.5, color: _muted)),
          ],
        ),
      );

  pw.Widget _heading(String text) => pw.Padding(
        padding: const pw.EdgeInsets.only(top: 12, bottom: 5),
        child: pw.Text(_t(text),
            style: pw.TextStyle(fontSize: 11.5, fontWeight: pw.FontWeight.bold, color: _ink)),
      );

  pw.Widget _body(String text, {double size = 9.5}) => pw.Text(
        _t(text),
        style: pw.TextStyle(fontSize: size, color: _ink, lineSpacing: 2.2),
      );

  pw.Widget _table(List<List<String>> rows) {
    if (rows.isEmpty) return pw.SizedBox();
    return pw.Table(
      border: pw.TableBorder.all(color: _line, width: 0.6),
      children: rows.map((row) {
        return pw.TableRow(
          children: row.map((cell) {
            return pw.Padding(
              padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 4),
              child: pw.Text(_t(cell),
                  style: const pw.TextStyle(fontSize: 8.5, color: _ink)),
            );
          }).toList(),
        );
      }).toList(),
    );
  }

  pw.Widget _answerLines(int lines) => pw.Column(
        children: List.generate(
          lines,
          (i) => pw.Container(
            height: 15,
            decoration: const pw.BoxDecoration(
              border: pw.Border(bottom: pw.BorderSide(color: _line, width: 0.5)),
            ),
          ),
        ),
      );

  pw.Widget _questionBlock(QuestionItem q, {bool showOptions = true}) => pw.Container(
        margin: const pw.EdgeInsets.only(bottom: 10),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.SizedBox(
                  width: 34,
                  child: pw.Text(q.number,
                      style: pw.TextStyle(fontSize: 9.5, fontWeight: pw.FontWeight.bold)),
                ),
                pw.Expanded(child: _body(q.prompt)),
                pw.SizedBox(
                  width: 46,
                  child: pw.Text('(${q.marks})',
                      textAlign: pw.TextAlign.right,
                      style: const pw.TextStyle(fontSize: 9, color: _muted)),
                ),
              ],
            ),
            if (q.table != null) ...[
              pw.SizedBox(height: 5),
              _table(q.table!),
            ],
            if (showOptions && q.options.isNotEmpty) ...[
              pw.SizedBox(height: 4),
              ...List.generate(q.options.length, (i) {
                final letter = String.fromCharCode(65 + i);
                return pw.Padding(
                  padding: const pw.EdgeInsets.only(left: 34, top: 2),
                  child: _body('$letter. ${q.options[i]}'),
                );
              }),
            ],
            pw.SizedBox(height: 6),
            if (q.type == QuestionType.mcq)
              pw.Padding(
                padding: const pw.EdgeInsets.only(left: 34),
                child: _body('Answer: ________', size: 9),
              )
            else if (q.type == QuestionType.essay)
              pw.Padding(
                padding: const pw.EdgeInsets.only(left: 34),
                child: _answerLines(14),
              )
            else
              pw.Padding(
                padding: const pw.EdgeInsets.only(left: 34),
                child: _answerLines((q.marks * 2).clamp(2, 10)),
              ),
          ],
        ),
      );

  // ------------------------------------------------------------- exam paper
  Future<File> examPaper(Paper paper) async {
    final subject = CapsData.subjectOrThrow(paper.subjectId);
    final spec = subject.paper(paper.paperNumber);
    final doc = _newDoc();
    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(40, 34, 40, 38),
        header: (context) => _header(subject, paper),
        footer: _footer,
        build: (context) => [
          pw.SizedBox(height: 18),
          pw.Container(
            padding: const pw.EdgeInsets.all(18),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: _line, width: 0.8),
              borderRadius: pw.BorderRadius.circular(4),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text('GRADE 12 ${subject.name.toUpperCase()}',
                    style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
                pw.SizedBox(height: 6),
                pw.Text(_t('${spec?.label ?? 'Paper'} - ${paper.title}'),
                    style: const pw.TextStyle(fontSize: 11, color: _muted)),
                pw.SizedBox(height: 14),
                pw.Row(children: [
                  pw.Expanded(
                      child: _body(
                          'Time: ${AppUtils.formatDuration(paper.durationMinutes)}', size: 10)),
                  pw.Expanded(
                      child: _body('Total marks: ${paper.totalMarks}', size: 10)),
                ]),
                pw.SizedBox(height: 4),
                pw.Row(children: [
                  pw.Expanded(child: _body('Session: ${paper.session} ${paper.year}', size: 10)),
                  pw.Expanded(
                      child: _body('Difficulty: ${paper.difficulty}', size: 10)),
                ]),
                pw.SizedBox(height: 12),
                pw.Text('INSTRUCTIONS TO CANDIDATES',
                    style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold)),
                pw.SizedBox(height: 4),
                ..._instructions(spec).map(
                  (line) => pw.Padding(
                    padding: const pw.EdgeInsets.only(bottom: 2),
                    child: _body('•  $line', size: 8.8),
                  ),
                ),
                pw.SizedBox(height: 10),
                _body(
                    'Name: ______________________________    Class: ____________    Date: ____________',
                    size: 9),
              ],
            ),
          ),
          if (spec != null) ...[
            _heading('Paper structure'),
            _table([
              ['Section / question', 'Marks'],
              ...spec.sections.map((s) => [s.title, '${s.marks}']),
              ['TOTAL', '${paper.totalMarks}'],
            ]),
          ],
          ...paper.sections.expand((section) => [
                _heading(section.title),
                if (section.instructions.trim().isNotEmpty) ...[
                  pw.Container(
                    padding: const pw.EdgeInsets.all(8),
                    color: _soft,
                    child: _body(section.instructions, size: 9),
                  ),
                  pw.SizedBox(height: 8),
                ],
                pw.Container(
                  padding: const pw.EdgeInsets.only(bottom: 3),
                  child: _body('Marks: ${section.marks}',
                      size: 8.5),
                ),
                pw.Divider(color: _line, height: 8),
                ...section.questions.map((q) => _questionBlock(q)),
              ]),
          pw.SizedBox(height: 14),
          pw.Container(
            padding: const pw.EdgeInsets.all(10),
            color: _soft,
            child: _body(
                'END OF PAPER. Total: ${paper.totalMarks} marks. '
                'Matric Mock is an independent practice tool and is not endorsed by the DBE.',
                size: 8.5),
          ),
        ],
      ),
    );
    return _save(doc, '${subject.shortName}_P${paper.paperNumber}_paper');
  }

  List<String> _instructions(PaperSpec? spec) {
    final list = <String>[
      'This paper consists of ${spec?.sections.length ?? 0} sections. Answer ALL questions.',
      'Read all instructions carefully before you answer.',
      'Number your answers exactly as the questions are numbered.',
      'Write neatly and legibly. Show all calculations where applicable.',
      'The marks for each question are shown in brackets.',
      'No answer book is provided; use the spaces in this paper.',
    ];
    if (spec != null) {
      list.add('Duration: ${AppUtils.formatDuration(spec.durationMinutes)}. '
          'Plan your time using the marks as a guide.');
    }
    return list;
  }

  // ------------------------------------------------------------------- memo
  Future<File> memo(Paper paper) async {
    final subject = CapsData.subjectOrThrow(paper.subjectId);
    final doc = _newDoc();
    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(40, 34, 40, 38),
        header: (context) => _header(subject, paper),
        footer: _footer,
        build: (context) => [
          pw.SizedBox(height: 16),
          pw.Text('MARKING GUIDELINE',
              style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 4),
          _body('${subject.name} - ${paper.title}', size: 10),
          _body('${paper.totalMarks} marks - ${AppUtils.formatDuration(paper.durationMinutes)}',
              size: 9),
          pw.SizedBox(height: 10),
          pw.Container(
            padding: const pw.EdgeInsets.all(8),
            color: _soft,
            child: _body(
                'Award marks as indicated. Accept any other correct, equivalent answer. '
                'Do not penalise language errors in content subjects unless the mark is for language.',
                size: 8.5),
          ),
          ...paper.sections.expand((section) => [
                _heading(section.title),
                ...section.questions.map((q) => pw.Container(
                      margin: const pw.EdgeInsets.only(bottom: 10),
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Row(
                            crossAxisAlignment: pw.CrossAxisAlignment.start,
                            children: [
                              pw.SizedBox(
                                width: 34,
                                child: pw.Text(q.number,
                                    style: pw.TextStyle(
                                        fontSize: 9.5, fontWeight: pw.FontWeight.bold)),
                              ),
                              pw.Expanded(child: _body(q.prompt, size: 9)),
                              pw.SizedBox(
                                width: 46,
                                child: pw.Text('(${q.marks})',
                                    textAlign: pw.TextAlign.right,
                                    style: const pw.TextStyle(fontSize: 9, color: _muted)),
                              ),
                            ],
                          ),
                          pw.Padding(
                            padding: const pw.EdgeInsets.only(left: 34, top: 4),
                            child: pw.Column(
                              crossAxisAlignment: pw.CrossAxisAlignment.start,
                              children: [
                                _body(q.memo.answer, size: 9),
                                if (q.memo.rubric.isNotEmpty) ...[
                                  pw.SizedBox(height: 3),
                                  ...q.memo.rubric.map((tick) => pw.Padding(
                                        padding: const pw.EdgeInsets.only(bottom: 1.5),
                                        child: _body('•  $tick', size: 8.7),
                                      )),
                                ],
                                pw.SizedBox(height: 3),
                                pw.Text(
                                  '${q.memo.cognitiveLevel} - ${q.memo.topic}',
                                  style: const pw.TextStyle(fontSize: 7.5, color: _muted),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    )),
              ]),
          pw.SizedBox(height: 10),
          _body('TOTAL: ${paper.totalMarks} marks', size: 10),
        ],
      ),
    );
    return _save(doc, '${subject.shortName}_P${paper.paperNumber}_memo');
  }

  // ------------------------------------------------------------ answer script
  Future<File> markedScript(Paper paper, ExamAttempt attempt) async {
    final subject = CapsData.subjectOrThrow(paper.subjectId);
    final doc = _newDoc();
    final score = attempt.score ?? 0;
    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(40, 34, 40, 38),
        header: (context) => _header(subject, paper),
        footer: _footer,
        build: (context) => [
          pw.SizedBox(height: 16),
          pw.Text('LEARNER ANSWER SCRIPT',
              style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 5),
          _body('${subject.name} - ${paper.title}', size: 10),
          if (attempt.proctor != null) ...[
            pw.SizedBox(height: 8),
            _proctorBlock(attempt),
          ],
          pw.SizedBox(height: 8),
          _table([
            ['Learner', 'Score', 'Percentage', 'CAPS level', 'Date'],
            [
              'Matric Mock learner',
              '${score.toStringAsFixed(score % 1 == 0 ? 0 : 1)} / ${paper.totalMarks}',
              '${attempt.percentage.toStringAsFixed(1)}%',
              'Level ${AppUtils.capsLevel(attempt.percentage)}',
              AppUtils.formatDateTime(
                  DateTime.fromMillisecondsSinceEpoch(attempt.submittedAtMs ?? attempt.startedAtMs)),
            ],
          ]),
          ...paper.sections.expand((section) => [
                _heading(section.title),
                ...section.questions.map((q) {
                  final answer = attempt.answers[q.id];
                  return pw.Container(
                    margin: const pw.EdgeInsets.only(bottom: 9),
                    padding: const pw.EdgeInsets.only(bottom: 6),
                    decoration: const pw.BoxDecoration(
                      border: pw.Border(bottom: pw.BorderSide(color: _line, width: 0.5)),
                    ),
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Row(
                          crossAxisAlignment: pw.CrossAxisAlignment.start,
                          children: [
                            pw.SizedBox(
                              width: 32,
                              child: pw.Text(q.number,
                                  style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold)),
                            ),
                            pw.Expanded(child: _body(q.prompt, size: 8.7)),
                            pw.SizedBox(
                              width: 60,
                              child: pw.Text(
                                '${(answer?.awardedMarks ?? 0).toStringAsFixed((answer?.awardedMarks ?? 0) % 1 == 0 ? 0 : 1)} / ${q.marks}',
                                textAlign: pw.TextAlign.right,
                                style: pw.TextStyle(
                                    fontSize: 9,
                                    fontWeight: pw.FontWeight.bold,
                                    color: _accent),
                              ),
                            ),
                          ],
                        ),
                        pw.Padding(
                          padding: const pw.EdgeInsets.only(left: 32, top: 3),
                          child: pw.Column(
                            crossAxisAlignment: pw.CrossAxisAlignment.start,
                            children: [
                              if (q.type == QuestionType.mcq)
                                _body(
                                    'Selected: ${answer?.selectedIndex == null ? 'none' : String.fromCharCode(65 + answer!.selectedIndex!)}   '
                                    'Correct: ${q.correctIndex == null ? '-' : String.fromCharCode(65 + q.correctIndex!)}',
                                    size: 8.7)
                              else
                                _body(
                                    (answer?.text.trim().isEmpty ?? true)
                                        ? 'No answer given.'
                                        : answer!.text,
                                    size: 8.7),
                              if ((answer?.feedback ?? '').trim().isNotEmpty) ...[
                                pw.SizedBox(height: 3),
                                pw.Text(_t('Feedback: ${answer!.feedback}'),
                                    style: pw.TextStyle(
                                        fontSize: 8.3,
                                        fontStyle: pw.FontStyle.italic,
                                        color: _muted)),
                              ],
                              pw.SizedBox(height: 3),
                              pw.Text(_t('Memo: ${q.memo.answer}'),
                                  style: const pw.TextStyle(fontSize: 7.8, color: _muted)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              ]),
        ],
      ),
    );
    return _save(doc, '${subject.shortName}_P${paper.paperNumber}_script');
  }

  // ---------------------------------------------------------------- results
  Future<File> resultsReport(Paper paper, ExamAttempt attempt) async {
    final subject = CapsData.subjectOrThrow(paper.subjectId);
    final doc = _newDoc();
    final level = AppUtils.capsLevel(attempt.percentage);
    final topicMap = _topicFeedback(paper, attempt);
    final feedback = Gamification.topicFeedback(paper, attempt);

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(40, 34, 40, 38),
        header: (context) => _header(subject, paper),
        footer: _footer,
        build: (context) => [
          pw.SizedBox(height: 16),
          pw.Text('RESULTS AND READINESS REPORT',
              style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 5),
          _body('${subject.name} - ${paper.title}', size: 10),
          pw.SizedBox(height: 12),
          pw.Row(children: [
            _statBox('${attempt.percentage.toStringAsFixed(1)}%', 'Score'),
            pw.SizedBox(width: 8),
            _statBox('${(attempt.score ?? 0).toStringAsFixed(0)}/${attempt.totalMarks}', 'Marks'),
            pw.SizedBox(width: 8),
            _statBox('Level $level', 'CAPS achievement'),
            pw.SizedBox(width: 8),
            _statBox(
                AppUtils.formatDuration((attempt.timeUsedSeconds / 60).round()), 'Time used'),
          ]),
          pw.SizedBox(height: 10),
          _body(AppUtils.capsLevelLabel(level), size: 10),
          if (attempt.proctor != null) ...[
            pw.SizedBox(height: 8),
            _proctorBlock(attempt),
          ],
          _heading('Section performance'),
          ...paper.sections.map((section) {
            var earned = 0.0;
            for (final q in section.questions) {
              earned += attempt.answers[q.id]?.awardedMarks ?? 0;
            }
            return _bar(section.title, earned, section.marks.toDouble());
          }),
          _heading('Topic performance'),
          ...topicMap.entries.map((e) => _bar(e.key, e.value[0], e.value[1])),
          _heading('Strengths'),
          _body(feedback.strengths.isEmpty ? 'Keep working on the basics.' : feedback.strengths.join(', '),
              size: 9),
          _heading('Focus areas'),
          _body(feedback.weaknesses.isEmpty ? 'No clear weak topics yet.' : feedback.weaknesses.join(', '),
              size: 9),
          _heading('Question breakdown'),
          _table([
            ['Q', 'Topic', 'Marks', 'Awarded'],
            ...paper.allQuestions.map((q) => [
                  q.number,
                  q.memo.topic,
                  '${q.marks}',
                  (attempt.answers[q.id]?.awardedMarks ?? 0).toStringAsFixed((attempt.answers[q.id]?.awardedMarks ?? 0) % 1 == 0 ? 0 : 1),
                ]),
          ]),
          pw.SizedBox(height: 12),
          _body(
              '${attempt.failedByProctor ? 'FAILED BY AI PROCTOR. This session counts as FAIL regardless of the score. ' : ''}'
              'This is a practice result. It is not an official DBE result and cannot be used for promotion.',
              size: 8),
        ],
      ),
    );
    return _save(doc, '${subject.shortName}_P${paper.paperNumber}_results');
  }

  pw.Widget _proctorBlock(ExamAttempt attempt) {
    final report = attempt.proctor;
    if (report == null) return pw.SizedBox();
    const red = PdfColor.fromInt(0xFFB91C1C);
    const softRed = PdfColor.fromInt(0xFFFEE2E2);
    if (!report.failed) {
      return pw.Container(
        width: double.infinity,
        padding: const pw.EdgeInsets.all(8),
        decoration: pw.BoxDecoration(
          color: const PdfColor.fromInt(0xFFDCFCE7),
          border: pw.Border.all(color: const PdfColor.fromInt(0xFF16A34A), width: 0.7),
        ),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text('AI PROCTOR RESULT: PASSED',
                style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold, color: _ink)),
            pw.SizedBox(height: 3),
            _body(report.summary, size: 8.8),
          ],
        ),
      );
    }
    return pw.Container(
      width: double.infinity,
      padding: const pw.EdgeInsets.all(9),
      decoration: pw.BoxDecoration(
        color: softRed,
        border: pw.Border.all(color: red, width: 1.2),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text('FAILED BY AI PROCTOR',
              style: pw.TextStyle(fontSize: 12.5, fontWeight: pw.FontWeight.bold, color: red)),
          pw.SizedBox(height: 3),
          _body(report.summary, size: 9),
          if (report.findings.isNotEmpty) ...[
            pw.SizedBox(height: 6),
            _table([
              ['Category', 'Reason', 'Time', 'Evidence'],
              ...report.findings.map((f) => [f.category, f.reason, f.time, f.evidence]),
            ]),
          ],
          pw.SizedBox(height: 5),
          pw.Text(
            'The final result for this session is FAIL. The score and any later marking '
            'step cannot override the AI proctor.',
            style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold, color: red),
          ),
        ],
      ),
    );
  }

  pw.Widget _statBox(String value, String label) => pw.Expanded(
        child: pw.Container(
          padding: const pw.EdgeInsets.symmetric(vertical: 8, horizontal: 6),
          decoration: pw.BoxDecoration(
            color: _soft,
            borderRadius: pw.BorderRadius.circular(3),
          ),
          child: pw.Column(
            children: [
              pw.Text(_t(value),
                  textAlign: pw.TextAlign.center,
                  style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold)),
              pw.SizedBox(height: 2),
              pw.Text(_t(label),
                  textAlign: pw.TextAlign.center,
                  style: const pw.TextStyle(fontSize: 7.5, color: _muted)),
            ],
          ),
        ),
      );

  pw.Widget _bar(String label, double earned, double total) {
    final ratio = total <= 0 ? 0.0 : (earned / total).clamp(0.0, 1.0);
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 7),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.center,
        children: [
          pw.SizedBox(width: 150, child: _body(label, size: 8.3)),
          pw.Container(
            width: 240,
            height: 8,
            color: _soft,
            child: pw.Row(children: [
              pw.Container(width: 240 * ratio, height: 8, color: _accent),
            ]),
          ),
          pw.SizedBox(width: 8),
          _body('${earned.toStringAsFixed(0)}/${total.toStringAsFixed(0)}', size: 8),
        ],
      ),
    );
  }

  Map<String, List<double>> _topicFeedback(Paper paper, ExamAttempt attempt) {
    final map = <String, List<double>>{};
    for (final q in paper.allQuestions) {
      final earned = attempt.answers[q.id]?.awardedMarks;
      if (earned == null) continue;
      final topic = q.memo.topic.isEmpty ? 'General' : q.memo.topic;
      map.putIfAbsent(topic, () => [0, 0]);
      map[topic]![0] += earned;
      map[topic]![1] += q.marks;
    }
    return map;
  }

  // --------------------------------------------------------------- integrity
  Future<File> integrityReport(ExamAttempt attempt, Paper paper) async {
    final subject = CapsData.subject(paper.subjectId);
    final report = attempt.integrity;
    final doc = _newDoc();
    final events = report?.events ?? const <ProctorEvent>[];
    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(40, 34, 40, 38),
        header: (context) => pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text('MATRIC MOCK - INTEGRITY REPORT',
                style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold, color: _accent)),
            pw.Text(_t(subject?.name ?? ''), style: const pw.TextStyle(fontSize: 8, color: _muted)),
          ],
        ),
        footer: _footer,
        build: (context) => [
          pw.SizedBox(height: 16),
          pw.Text('EXAM INTEGRITY REPORT',
              style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 8),
          _table([
            ['Exam', 'Submitted', 'Risk score', 'Rating', 'Warnings'],
            [
              paper.title,
              AppUtils.formatDateTime(DateTime.fromMillisecondsSinceEpoch(
                  attempt.submittedAtMs ?? attempt.startedAtMs)),
              '${(report?.riskScore ?? 0).toStringAsFixed(0)}/100',
              report?.rating.toUpperCase() ?? 'CLEAN',
              '${report?.warningsIssued ?? 0}',
            ],
          ]),
          pw.SizedBox(height: 10),
          pw.Container(
            padding: const pw.EdgeInsets.all(9),
            color: _soft,
            child: _body(report?.summary ?? 'No integrity data recorded.', size: 9),
          ),
          if (report?.autoSubmitted == true) ...[
            pw.SizedBox(height: 6),
            _body('The exam was submitted automatically by the proctoring rules.', size: 9),
          ],
          if (attempt.proctor != null) ...[
            _heading('AI proctor decision'),
            _proctorBlock(attempt),
          ],
          _heading('Event timeline'),
          if (events.isEmpty)
            _body('No events were recorded.', size: 9)
          else
            _table([
              ['Time', 'Event', 'Severity', 'Detail', 'Risk'],
              ...events.map((e) => [
                    AppUtils.formatDateTime(
                        DateTime.fromMillisecondsSinceEpoch(e.timestampMs)),
                    _eventLabel(e.type),
                    e.severity,
                    e.detail,
                    '+${e.riskDelta.toStringAsFixed(1)}',
                  ]),
            ]),
          pw.SizedBox(height: 12),
          _body(
              'The integrity report is generated on the device. It records detector events only. '
              'A flag is a signal for review, not proof of dishonesty.',
              size: 8),
        ],
      ),
    );
    return _save(doc, 'integrity_report');
  }

  // ------------------------------------------------------------ AI run log
  Future<File> thinkingReport(GenerationLog log, {Paper? paper}) async {
    final doc = _newDoc();
    final report = paper?.moderation;
    final checks = log.checks.isNotEmpty
        ? log.checks
        : (paper != null
            ? (() {
                final spec = CapsData.paper(paper.subjectId, paper.paperNumber);
                return spec == null ? <GenCheck>[] : GenerationLog.paperChecks(paper, spec);
              })()
            : <GenCheck>[]);

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(40, 34, 40, 38),
        header: (context) => pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text('MATRIC MOCK - AI RUN RECORD',
                style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold, color: _accent)),
            pw.Text(_t('${log.subjectName} - Paper ${log.paperNumber}'),
                style: const pw.TextStyle(fontSize: 8, color: _muted)),
          ],
        ),
        footer: _footer,
        build: (context) => [
          pw.SizedBox(height: 16),
          pw.Text('AI RUN RECORD',
              style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 4),
          _body(log.paperTitle, size: 10),
          _body('${log.statusLabel} - ${AppUtils.formatDateTime(
              DateTime.fromMillisecondsSinceEpoch(log.startedAtMs))}', size: 9),
          pw.SizedBox(height: 8),
          pw.Container(
            padding: const pw.EdgeInsets.all(8),
            color: _soft,
            child: _body(
                log.summary.isEmpty ? 'No summary was recorded.' : log.summary,
                size: 9),
          ),
          if (log.partialNote.isNotEmpty) ...[
            pw.SizedBox(height: 6),
            _body('Partial run: ${log.partialNote}', size: 8.5),
          ],
          _heading('Time, limits and tokens'),
          _table([
            ['Item', 'Value'],
            ['Time budget', '${log.budgetMinutes} min'],
            ['Time used', '${log.elapsedSeconds ~/ 60} min ${log.elapsedSeconds % 60} s'],
            ['Per-request timeout', '${log.requestTimeoutSeconds} s'],
            ['Requests sent', '${log.requests}'],
            ['Retries', '${log.retries}'],
            ['Repair passes', '${log.attempts > 1 ? log.attempts - 1 : 0}'],
            ['Model', log.model.isEmpty ? 'not recorded' : log.model],
            if (log.reviewerModel.isNotEmpty) ['Reviewer model', log.reviewerModel],
            ['Tokens in', '${log.promptTokens}'],
            ['Tokens out', '${log.completionTokens}'],
          ]),
          _heading('Stage timeline'),
          if (log.stages.isEmpty)
            _body('No stages were recorded.', size: 9)
          else
            _table([
              ['Stage', 'Start', 'Length (s)', 'Note'],
              ...log.stages.map((s) {
                final start = DateTime.fromMillisecondsSinceEpoch(s.startedAtMs);
                final clock = '${start.hour.toString().padLeft(2, '0')}:'
                    '${start.minute.toString().padLeft(2, '0')}:'
                    '${start.second.toString().padLeft(2, '0')}';
                final secs = s.durationMs(log.finishedAtMs == 0 ? null : log.finishedAtMs) / 1000;
                return [s.label, clock, secs.toStringAsFixed(1), s.note ?? ''];
              }),
            ]),
          _heading('Model reasoning (summary)'),
          _body(
              log.reasoningFromProvider && log.reasoningSummary.trim().isNotEmpty
                  ? 'The provider sent reasoning text. This is a summary of that text, '
                      'not verbatim chain-of-thought:\n\n${log.reasoningSummary}'
                  : 'The provider sent no reasoning text for this run. Matric Mock shows '
                      'stages, content and checks only. It does not invent reasoning.',
              size: 8.8),
          _heading('Checks'),
          if (checks.isEmpty)
            _body('No checks were recorded.', size: 9)
          else
            _table([
              ['Check', 'Result', 'Detail'],
              ...checks.map((c) => [c.name, c.passed ? 'PASS' : 'FAIL', c.detail]),
            ]),
          _heading('Moderator report'),
          if (report == null)
            _body('No moderator report is stored for this paper.', size: 9)
          else ...[
            _table([
              ['Score', 'Approved', 'Model'],
              ['${report.score}/100', report.approved ? 'Yes' : 'No', report.model],
            ]),
            pw.SizedBox(height: 5),
            _body(report.summary, size: 9),
            if (report.issues.isNotEmpty) ...[
              pw.SizedBox(height: 5),
              _table([
                ['Severity', 'Category', 'Issue', 'Fix'],
                ...report.issues.map((i) => [i.severity, i.category, i.detail, i.suggestion]),
              ]),
            ],
          ],
          _heading('What the app repaired'),
          if (log.repairs.isEmpty)
            _body('Nothing needed repair.', size: 9)
          else
            ...log.repairs.map((r) => pw.Padding(
                  padding: const pw.EdgeInsets.only(bottom: 2),
                  child: _body('-  $r', size: 8.8),
                )),
          _heading('Web searches used'),
          if (log.webSearches.isEmpty)
            _body('No web search was used.', size: 9)
          else
            ...log.webSearches.map((q) => pw.Padding(
                  padding: const pw.EdgeInsets.only(bottom: 2),
                  child: _body('-  $q', size: 8.8),
                )),
          pw.SizedBox(height: 12),
          _body(
              'This log records one AI run on this phone. It is not a DBE document and '
              'it is not proof that the paper is correct. Check the paper before learners '
              'use it.',
              size: 8),
        ],
      ),
    );
    return _save(doc, 'ai_run_${log.subjectId}_${log.paperNumber}_${log.id}');
  }

  String _eventLabel(String type) {
    const labels = {
      'lifecycle': 'Left the app',
      'screenOff': 'Screen off',
      'appSwitch': 'App switch',
      'splitScreen': 'Split screen',
      'pip': 'Picture-in-picture',
      'overlay': 'Overlay detected',
      'displayChange': 'Display change',
      'rotation': 'Rotation',
      'keyboard': 'Keyboard',
      'paste': 'Paste attempt',
      'multiTouch': 'Multiple fingers',
      'longGesture': 'Long gesture',
      'volume': 'Volume key',
      'screenshot': 'Screenshot attempt',
      'debugger': 'Debugger',
      'root': 'Rooted device',
      'emulator': 'Emulator',
      'noFace': 'No face',
      'multipleFaces': 'Multiple faces',
      'presenceUnavailable': 'Presence check',
      'aiModerator': 'AI moderator',
    };
    return labels[type] ?? type;
  }

  // ---------------------------------------------------- study coach exports
  Future<File> _saveText(String name, String content, String extension) async {
    final dir = await _dir();
    final file = File('${dir.path}/${_safe(name)}.$extension');
    await file.writeAsString(content, flush: true);
    return file;
  }

  static String _csvCell(Object? value) {
    final text = (value ?? '').toString().replaceAll('\r\n', '\n');
    if (text.contains(',') || text.contains('"') || text.contains('\n')) {
      return '"${text.replaceAll('"', '""')}"';
    }
    return text;
  }

  static String _csvRow(List<Object?> cells) => cells.map(_csvCell).join(',');

  static String _isoDayMs(int ms) {
    final d = DateTime.fromMillisecondsSinceEpoch(ms);
    String two(int v) => v.toString().padLeft(2, '0');
    return '${d.year}-${two(d.month)}-${two(d.day)}';
  }

  static String _paperLabel(ExamAttempt attempt) =>
      attempt.mode == ExamMode.practice || attempt.paperNumber <= 0
          ? 'Practice'
          : 'Paper ${attempt.paperNumber}';

  static String _outcomeLabel(ExamAttempt attempt) {
    if (!attempt.submitted) return 'In progress';
    return attempt.failedByProctor ? 'FAILED BY AI PROCTOR' : 'Completed';
  }

  static String _proctorLabel(ExamAttempt attempt) {
    final proctor = attempt.proctor;
    if (proctor == null) return '';
    return proctor.passed ? 'Passed' : 'Failed';
  }

  /// CSV text for the full attempt history (pure, used by tests).
  static String attemptHistoryCsvText(List<ExamAttempt> attempts) {
    final rows = <String>[
      _csvRow([
        'Date',
        'Subject',
        'Paper',
        'Paper title',
        'Mode',
        'Score',
        'Total marks',
        'Percentage',
        'CAPS level',
        'Outcome',
        'Time used (min)',
        'AI proctor',
      ]),
    ];
    for (final a in attempts) {
      rows.add(_csvRow([
        _isoDayMs(a.submittedAtMs ?? a.startedAtMs),
        CapsData.subjectName(a.subjectId),
        _paperLabel(a),
        a.paperTitle,
        a.mode == ExamMode.exam ? 'Timed exam' : 'Practice',
        (a.score ?? 0).toStringAsFixed(1),
        a.totalMarks,
        a.percentage.toStringAsFixed(1),
        AppUtils.capsLevel(a.percentage),
        _outcomeLabel(a),
        (a.timeUsedSeconds / 60).round(),
        _proctorLabel(a),
      ]));
    }
    return '${rows.join('\n')}\n';
  }

  /// CSV text for the revision bank (pure, used by tests).
  static String revisionBankCsvText(List<RevisionCard> cards) {
    final rows = <String>[
      _csvRow([
        'ID',
        'Subject',
        'Topic',
        'Question',
        'Model answer',
        'Marks',
        'Interval days',
        'Reviews',
        'Correct reviews',
        'Created',
        'Next review',
        'Last reviewed',
      ]),
    ];
    for (final c in cards) {
      rows.add(_csvRow([
        c.id,
        CapsData.subjectName(c.subjectId),
        c.topic,
        c.questionText,
        c.modelAnswer,
        c.marks,
        c.intervalDays,
        c.reviews,
        c.correctCount,
        _isoDayMs(c.createdAtMs),
        _isoDayMs(c.nextReviewAtMs),
        c.lastReviewedAtMs == null ? '' : _isoDayMs(c.lastReviewedAtMs!),
      ]));
    }
    return '${rows.join('\n')}\n';
  }

  Future<File> attemptHistoryCsv(List<ExamAttempt> attempts) =>
      _saveText('matric_mock_attempt_history', attemptHistoryCsvText(attempts), 'csv');

  Future<File> revisionBankCsv(List<RevisionCard> cards) =>
      _saveText('matric_mock_revision_bank', revisionBankCsvText(cards), 'csv');

  pw.Widget _docHeader(String right) => pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text('MATRIC MOCK',
              style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold, color: _accent)),
          pw.Text(_t(right), style: const pw.TextStyle(fontSize: 8.5, color: _muted)),
        ],
      );

  /// Clean PDF of the full attempt history, in the same style as the results
  /// reports.
  Future<File> attemptHistoryPdf(List<ExamAttempt> attempts) async {
    final doc = _newDoc();
    final average = attempts.isEmpty
        ? 0.0
        : attempts.map((a) => a.percentage).reduce((a, b) => a + b) / attempts.length;
    final best = attempts.isEmpty
        ? 0.0
        : attempts.map((a) => a.percentage).reduce((a, b) => a > b ? a : b);
    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(40, 34, 40, 38),
        header: (context) => _docHeader('Attempt history'),
        footer: _footer,
        build: (context) => [
          pw.SizedBox(height: 16),
          pw.Text('ATTEMPT HISTORY',
              style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 5),
          _body(
              'All finished exams and practice sessions on this device. '
              'Generated ${AppUtils.formatDateTime(DateTime.now())}.',
              size: 9),
          pw.SizedBox(height: 12),
          pw.Row(children: [
            _statBox('${attempts.length}', 'Attempts'),
            pw.SizedBox(width: 8),
            _statBox('${average.toStringAsFixed(1)}%', 'Average'),
            pw.SizedBox(width: 8),
            _statBox('${best.toStringAsFixed(1)}%', 'Best mark'),
          ]),
          _heading('Every attempt'),
          if (attempts.isEmpty)
            _body('No attempts have been recorded yet.', size: 9)
          else
            _table([
              ['Date', 'Subject', 'Paper', 'Mode', 'Score', '%', 'Level', 'Outcome', 'Proctor'],
              ...attempts.map((a) => [
                    _isoDayMs(a.submittedAtMs ?? a.startedAtMs),
                    CapsData.subjectName(a.subjectId),
                    _paperLabel(a),
                    a.mode == ExamMode.exam ? 'Timed exam' : 'Practice',
                    '${(a.score ?? 0).toStringAsFixed(1)}/${a.totalMarks}',
                    a.percentage.toStringAsFixed(1),
                    '${AppUtils.capsLevel(a.percentage)}',
                    _outcomeLabel(a),
                    _proctorLabel(a),
                  ]),
            ]),
          pw.SizedBox(height: 12),
          _body(
              'This is a practice record from Matric Mock. It is not an official DBE '
              'result and cannot be used for promotion.',
              size: 8),
        ],
      ),
    );
    return _save(doc, 'matric_mock_attempt_history');
  }

  /// Clean PDF of the revision bank with each card's next review date.
  Future<File> revisionBankPdf(List<RevisionCard> cards) async {
    final doc = _newDoc();
    final now = DateTime.now();
    final due = cards.where((c) => SpacedRepetition.isDue(c, now)).length;
    final reviewed = cards.fold<int>(0, (sum, c) => sum + c.reviews);
    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(40, 34, 40, 38),
        header: (context) => _docHeader('Revision bank'),
        footer: _footer,
        build: (context) => [
          pw.SizedBox(height: 16),
          pw.Text('REVISION BANK',
              style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 5),
          _body(
              'Wrong and partly wrong answers, with review dates spaced at '
              '1, 3, 7 and 14 days. Generated ${AppUtils.formatDateTime(now)}.',
              size: 9),
          pw.SizedBox(height: 12),
          pw.Row(children: [
            _statBox('${cards.length}', 'Cards'),
            pw.SizedBox(width: 8),
            _statBox('$due', 'Due today'),
            pw.SizedBox(width: 8),
            _statBox('$reviewed', 'Reviews done'),
          ]),
          _heading('Cards'),
          if (cards.isEmpty)
            _body('The revision bank is empty. Wrong answers from marked papers will appear here.',
                size: 9)
          else
            ...List.generate(cards.length, (i) {
              final c = cards[i];
              final days = SpacedRepetition.daysUntilReview(c, now);
              final dueLabel = days <= 0 ? 'due today' : 'in $days day${days == 1 ? '' : 's'}';
              return pw.Container(
                margin: const pw.EdgeInsets.only(bottom: 9),
                padding: const pw.EdgeInsets.only(bottom: 6),
                decoration: const pw.BoxDecoration(
                  border: pw.Border(bottom: pw.BorderSide(color: _line, width: 0.5)),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Row(
                      children: [
                        pw.Expanded(
                          child: pw.Text(
                            _t('#${i + 1}  ${CapsData.subjectName(c.subjectId)} - ${c.topic}'),
                            style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold),
                          ),
                        ),
                        pw.Text(
                          _t('Next review: ${_isoDayMs(c.nextReviewAtMs)} ($dueLabel)'),
                          style: const pw.TextStyle(fontSize: 8, color: _muted),
                        ),
                      ],
                    ),
                    pw.SizedBox(height: 3),
                    _body('Question: ${c.questionText}', size: 8.7),
                    pw.SizedBox(height: 2),
                    _body('Memo: ${c.modelAnswer}', size: 8.3),
                    pw.SizedBox(height: 2),
                    pw.Text(
                      _t('Interval: ${c.intervalDays} day${c.intervalDays == 1 ? '' : 's'} - '
                          'Reviews: ${c.reviews} - Correct: ${c.correctCount} - '
                          'Marks: ${c.marks}'),
                      style: const pw.TextStyle(fontSize: 7.5, color: _muted),
                    ),
                  ],
                ),
              );
            }),
          pw.SizedBox(height: 10),
          _body(
              'Matric Mock keeps this bank on the device. It is a study aid, not a DBE document.',
              size: 8),
        ],
      ),
    );
    return _save(doc, 'matric_mock_revision_bank');
  }
}
