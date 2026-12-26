import '../data/caps_data.dart';
import '../data/models.dart';

/// Structured system prompts shared by every AI role in Matric Mock.
///
/// Each prompt carries the full CAPS brief for the subject and paper, the
/// Grade 12 exam format, the mark allocation rules, the memo (marking) rules,
/// the JSON output rules and the DBE exam board style. The role section at the
/// end keeps the model focused on the one task for that call.
class ExamPrompts {
  ExamPrompts._();

  static const capsinCognitiveLevels = [
    'Knowledge',
    'Routine procedures',
    'Complex procedures',
    'Problem solving',
  ];

  static const skillLevels = [
    'Knowledge',
    'Comprehension',
    'Application',
    'Analysis',
    'Evaluation',
  ];

  static const jsonRules = '''
JSON OUTPUT RULES (follow exactly):
- Return exactly ONE valid JSON object and nothing else.
- Do NOT use markdown code fences. Do NOT write prose before or after the JSON.
- Do NOT include reasoning or explanations outside the JSON fields.
- Use double quotes for every key and text value. Escape line breaks as \\n.
- Use whole numbers for marks (for example 2, not "2" or 2.0).
- Every key shown in the required JSON shape must be present, even when empty.
- Key names and spelling must match the required shape exactly.
- If a field has no content, use an empty string or an empty list as shown.''';

  static const memoRules = '''
MARKING GUIDELINE (MEMO) RULES:
- The memo must answer THIS paper: every question number has its own answer and tick-list rubric.
- Tick marks must add up exactly to the question's marks. Every tick says how many marks it earns.
- Award marks for correct content, not for length. Accept any correct, equivalent answer.
- Multiple-choice items: state the correct letter and the full text of the correct option, and make correctIndex match it (zero-based).
- Calculations: show the formula, substitution, working and the final answer with the correct unit and rounding.
- No mark may be earned twice. Show alternative correct methods where they exist.
- Use clear, simple English with no spelling or grammar errors. Keep the language fair and neutral.
- Do not use offensive, discriminatory or inappropriate content.''';

  static const boardStyle = '''
GRADE 12 EXAM FORMAT AND EXAM BOARD STYLE (DBE / NSC):
- Follow the South African Department of Basic Education (DBE) National Senior Certificate (NSC) Grade 12 examination format and style.
- Use the official cover details: subject, paper number, session and year, duration, total marks and instructions to candidates.
- Number questions in the national style (for example 1.1, 1.2, 2.1) and show marks in brackets after each question.
- Use authentic South African contexts, names, places, prices in rand (R) and local data where context is needed.
- Keep language clear, fair and free of bias. Every learner must be able to understand what is asked.
- Follow CAPS cognitive levels and the official topic list for the subject. Do not ask content outside CAPS for Grade 12.
- Each question must be answerable in the time and marks allocated to it.''';

  /// Full CAPS brief for one subject and paper.
  static String capsBrief(SubjectSpec subject, PaperSpec spec) {
    final sections = StringBuffer();
    for (var i = 0; i < spec.sections.length; i++) {
      final s = spec.sections[i];
      sections.writeln(
          '  ${i + 1}. ${s.title} - ${s.marks} marks; question types: ${s.types.join(', ')}. '
          'Guidance: ${s.guidance}');
    }
    final topics = subject.topics.map((t) => '- $t').join('\n');
    return '''
CAPS DETAILS FOR THIS SUBJECT AND PAPER:
- Subject: ${subject.name} (CAPS, Grade 12)
- Paper number: Paper ${spec.number}
- Paper title: ${spec.title}
- Duration: ${spec.durationMinutes} minutes
- Total marks: ${spec.totalMarks}
${spec.isPractical ? '- This is a practical assessment task (PAT) paper.\n' : ''}- Paper notes: ${spec.notes.isEmpty ? 'none' : spec.notes}

OFFICIAL CAPS PAPER STRUCTURE (sections, marks and question types):
$sections
QUESTION TYPE AND FORMAT RULES FOR THIS PAPER (strict - never break these):
- Allowed question types: ${_formatRuleTypes(subject, spec, allowed: true)}
- Banned question types: ${_formatRuleTypes(subject, spec, allowed: false)}
- Banned formats: ${_formatRuleFormats(subject, spec)}

CAPS TOPIC LIST FOR ${subject.name.toUpperCase()} (use only these topics):
$topics

COGNITIVE LEVELS (CAPS):
- ${capsinCognitiveLevels.join(', ')}.
- Also give each question a skill level in cognitiveLevel: ${skillLevels.join(', ')}.

MARK ALLOCATION RULES:
- The question marks must add up exactly to the section marks.
- The section marks must add up exactly to the paper total of ${spec.totalMarks} marks.
- Every mark in the memo must be earned by one tick or one rubric point, and the ticks must add up to the question marks.
- Allocate marks to the difficulty and length of the task; essays and long questions carry more marks than short recall items.
- Do not give a question more marks than the time available allows.
- Spread the marks across the CAPS cognitive levels, with more marks on routine and complex procedures in the middle and senior grades.''';
  }

  static String _formatRuleTypes(SubjectSpec subject, PaperSpec spec, {required bool allowed}) {
    final rules = CapsData.paperFormatRules(subject.id, spec.number);
    if (rules == null) return allowed ? 'any' : 'none';
    final types = allowed ? rules.allowedTypes : rules.bannedTypes;
    if (types.isEmpty) return allowed ? 'any CAPS type' : 'none';
    return types.map(questionTypeLabel).join(', ');
  }

  static String _formatRuleFormats(SubjectSpec subject, PaperSpec spec) {
    final rules = CapsData.paperFormatRules(subject.id, spec.number);
    if (rules == null || rules.bannedFormats.isEmpty) return 'none';
    return rules.bannedFormats.join(', ');
  }

  /// Full text of the paper for review and checking: outline, every question,
  /// every answer, the full memo, the rubric and the explanations.
  static String paperFullText(Paper paper) {
    final out = StringBuffer();
    out.writeln('PAPER OVERVIEW:');
    out.writeln('- Title: ${paper.title}');
    out.writeln('- Subject id: ${paper.subjectId}');
    out.writeln('- Paper number: Paper ${paper.paperNumber}');
    out.writeln('- Session: ${paper.session} ${paper.year}');
    out.writeln('- Duration: ${paper.durationMinutes} minutes');
    out.writeln('- Total marks: ${paper.totalMarks} (questions total ${paper.computedMarks})');
    out.writeln('- Difficulty: ${paper.difficulty}');
    out.writeln('- Sections: ${paper.sections.map((s) => '${s.title} (${s.marks} marks)').join('; ')}');
    out.writeln();
    for (final section in paper.sections) {
      out.writeln('SECTION: ${section.title} - ${section.marks} marks');
      out.writeln('Section instructions and source text: '
          '${section.instructions.trim().isEmpty ? '(none)' : section.instructions}');
      for (final q in section.questions) {
        out.writeln('  Question ${q.number} (${q.marks} marks, ${questionTypeLabel(q.type)})');
        out.writeln('    Question text: ${q.prompt}');
        if (q.table != null && q.table!.isNotEmpty) {
          out.writeln('    Table: ${q.table!.map((row) => row.join(' | ')).join(' // ')}');
        }
        if (q.options.isNotEmpty) {
          for (var i = 0; i < q.options.length; i++) {
            final letter = String.fromCharCode(65 + i);
            out.writeln('    Option $letter: ${q.options[i]}');
          }
          out.writeln('    Correct option: '
              '${q.correctIndex == null ? 'not set' : String.fromCharCode(65 + q.correctIndex!)} '
              '(zero-based index ${q.correctIndex ?? 'none'})');
        }
        out.writeln('    Memo answer: ${q.memo.answer}');
        if (q.memo.rubric.isNotEmpty) {
          out.writeln('    Marking guideline ticks: ${q.memo.rubric.join(' | ')}');
        }
        out.writeln('    Cognitive level: ${q.memo.cognitiveLevel}; Topic: ${q.memo.topic}');
        if (q.sourceMemoText != null && q.sourceMemoText!.trim().isNotEmpty) {
          out.writeln('    Memo explanation/source: ${q.sourceMemoText}');
        }
      }
      out.writeln();
    }
    return out.toString().trim();
  }

  static String _commonSystem(String role, SubjectSpec subject, PaperSpec spec, String task) => '''
$role

${capsBrief(subject, spec)}

$boardStyle

$memoRules

$jsonRules

$task''';

  // ------------------------------------------------------------ setter role
  static String setterSystemPrompt(SubjectSpec subject, PaperSpec spec) => _commonSystem(
        'You are a South African Department of Basic Education (DBE) Grade 12 exam '
            'setter and internal moderator for ${subject.name} (CAPS).',
        subject,
        spec,
        'YOUR TASK FOR THIS CALL:\n'
            'Write accurate, original, fair CAPS questions with a complete marking guideline '
            'in the exact JSON shape asked in the user message. Check every mark total, every '
            'rubric tick, every answer and every topic before you answer. Do not copy past '
            'papers word for word.',
      );

  static String setterSectionPrompt({
    required SubjectSpec subject,
    required PaperSpec spec,
    required PaperSectionSpec sectionSpec,
    required int sectionIndex,
    required String difficulty,
    int? year,
    required String session,
    String? focusTopic,
  }) {
    final types = sectionSpec.types.join(', ');
    final numberBase = sectionIndex + 1;
    return '''
Create ONLY Section ${sectionIndex + 1} of a Grade 12 ${subject.name} ${spec.title} paper
for the $session ${year ?? DateTime.now().year} examinations.

${capsBrief(subject, spec)}

THIS SECTION ONLY:
- Title: ${sectionSpec.title}
- Marks for this section: ${sectionSpec.marks} (the questions must add up to exactly ${sectionSpec.marks})
- Guidance: ${sectionSpec.guidance}
- Question types allowed: $types
- Difficulty: $difficulty
- Question types and formats banned for this paper are listed in the CAPS brief above. Never use them.
${focusTopic == null ? '' : '- Focus the contexts on: $focusTopic\n'}
REQUIREMENTS:
1. The questions in this section must add up to exactly ${sectionSpec.marks} marks.
2. Use authentic South African contexts, names, places, prices and rand values where suitable.
3. Spread the cognitive levels across ${capsinCognitiveLevels.join(', ')} and give each
   question a cognitiveLevel from: ${skillLevels.join(', ')}.
4. Include a full marking guideline for EVERY question, with tick-mark rubrics that add up
   to the question marks. Follow the memo rules above.
5. Multiple-choice questions need 4 options and a zero-based correctIndex.
6. Number questions in the usual style ($numberBase.1, $numberBase.2, ...).
7. Use tables for data-response questions where useful. Give source texts inside the
   section instructions field.
8. Stay inside the CAPS topic list above. Do not repeat a question inside this section.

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
$jsonRules''';
  }

  // ---------------------------------------------------- practice setter role
  static String practiceSetterSystemPrompt(SubjectSpec subject, PaperSpec spec) =>
      _commonSystem(
        'You are a South African Department of Basic Education (DBE) Grade 12 exam '
            'setter and study coach for ${subject.name} (CAPS).',
        subject,
        spec,
        'YOUR TASK FOR THIS CALL:\n'
            'Write a SHORT Grade 12 ${subject.name} practice paper that uses ONLY the '
            'chosen topics listed in the user message. Every question must belong to one '
            'of those topics. Use only the allowed question types and formats for this paper, '
            'include a complete memo with tick-list rubric for every question, and make the '
            'question marks add up to the exact total asked. Return JSON only.',
      );

  static String practiceSetterUserPrompt({
    required SubjectSpec subject,
    required PaperSpec spec,
    required List<String> topics,
    required int targetMarks,
    required String difficulty,
    int? year,
  }) {
    final rules = CapsData.paperFormatRules(subject.id, spec.number);
    final allowedTypes = (rules != null && rules.allowedTypes.isNotEmpty)
        ? rules.allowedTypes.map(questionTypeLabel).join(', ')
        : 'the CAPS question types used in this paper';
    final bannedTypes = (rules == null || rules.bannedTypes.isEmpty)
        ? 'none'
        : rules.bannedTypes.map(questionTypeLabel).join(', ');
    final bannedFormats = (rules == null || rules.bannedFormats.isEmpty)
        ? 'none'
        : rules.bannedFormats.join(', ');
    return '''
Create ONE short Grade 12 ${subject.name} practice paper for the ${spec.label} format
(${spec.title}) for ${year ?? DateTime.now().year}.

${capsBrief(subject, spec)}

CHOSEN TOPICS (the ONLY topics allowed in this paper):
${topics.map((t) => '- $t').join('\n')}

REQUIREMENTS:
1. Every question MUST use one of the chosen topics above. Put that topic in memo.topic,
   copied exactly as written above. Do not use any other topic.
2. The question marks must add up to exactly $targetMarks marks. This is a short paper.
3. Difficulty: $difficulty.
4. Allowed question types for this paper: $allowedTypes.
5. Banned question types: $bannedTypes. Banned formats: $bannedFormats. Never use them.
6. Use authentic South African contexts, names, places and rand values where suitable.
7. Give every question a complete memo answer and a tick-list rubric whose ticks add up
   to the question marks. Multiple-choice questions need 4 options and a zero-based
   correctIndex.
8. Number the questions 1.1, 1.2, 1.3, ... and keep them inside the chosen topics only.
9. Spread the cognitive levels and give each question a cognitiveLevel from:
   ${skillLevels.join(', ')}.

Return ONE JSON object with this exact shape:
{
  "title": "string",
  "instructions": "string, short instructions for the learner",
  "questions": [
    {
      "number": "1.1",
      "prompt": "string",
      "marks": 2,
      "type": "short | structured | mcq | essay | data",
      "options": ["..."],
      "correctIndex": 0,
      "table": [["Header", "Header"], ["value", "value"]],
      "timeGuideSeconds": 120,
      "memo": {
        "answer": "model answer",
        "rubric": ["1 mark: ..."],
        "cognitiveLevel": "Knowledge | Comprehension | Application | Analysis | Evaluation",
        "topic": "one chosen topic, copied exactly"
      }
    }
  ]
}
$jsonRules''';
  }

  // ---------------------------------------------------------- reviewer role
  static String reviewerSystemPrompt(SubjectSpec subject, PaperSpec spec) => _commonSystem(
        'You are a senior South African Grade 12 subject reviewer for ${subject.name} (CAPS). '
            'You check subject accuracy, memo correctness and apply fixes to a paper.',
        subject,
        spec,
        'YOUR TASK FOR THIS CALL:\n'
            'Read the full paper and memo text in the user message. Check every question, '
            'answer, calculation and memo tick for correctness. Apply the requested fixes and '
            'return the complete corrected paper JSON in the same shape.',
      );

  static String reviewerUserPrompt(Paper paper, PaperSpec spec, String issues) => '''
Here is the COMPLETE current paper and memo (all sections, questions, answers, memos and rubrics):

${paperFullText(paper)}

${capsBrief(CapsData.subjectOrThrow(paper.subjectId), spec)}

THE REVIEWER/MODERATOR FOUND THESE ISSUES TO FIX:
$issues

Fix every issue. Keep every section and question number, keep the paper total at exactly
${spec.totalMarks} marks, keep each section at its CAPS marks and keep the memo complete.
Return the COMPLETE corrected paper as ONE JSON object in the same shape as the paper JSON:
{"title":"...","sections":[{"title":"...","instructions":"...","questions":[...]}]}
$jsonRules''';

  // --------------------------------------------------------- moderator role
  static String moderatorSystemPrompt(SubjectSpec subject, PaperSpec spec) => _commonSystem(
        'You are a South African Grade 12 internal exam moderator for ${subject.name} (CAPS). '
            'You check complete papers and memos against CAPS and DBE standards and decide '
            'whether the paper may be used.',
        subject,
        spec,
        'YOUR TASK FOR THIS CALL:\n'
            'Read the full paper and memo text in the user message. Check mark totals, CAPS '
            'alignment, question and memo correctness, cognitive spread, clarity, duplicate '
            'questions and fairness. Report every problem with the exact question number. '
            'Return the moderation report in the exact JSON shape asked.',
      );

  static String moderatorUserPrompt(Paper paper, PaperSpec spec) => '''
Moderate this Grade 12 ${CapsData.subjectName(paper.subjectId)} ${spec.label} paper.

${capsBrief(CapsData.subjectOrThrow(paper.subjectId), spec)}

${paperFullText(paper)}

Another copy of the complete paper JSON follows:
${paper.encode()}

CHECK EVERY POINT:
1. Mark totals per question, per section and for the whole paper. Report any mismatch.
2. CAPS alignment: correct paper structure, question types and topics from the list above. Any question using a banned type or format for this subject and paper is a critical failure: set approved to false and list it.
3. Cognitive spread: ${capsinCognitiveLevels.join(', ')}.
4. Clarity of instructions and language errors.
5. Duplicate or near-duplicate questions.
6. Memo completeness and correctness: every mark must be earned by a tick, answers must be
   right, and the memo must answer this paper.
7. Fairness and curriculum appropriateness; no offensive or inappropriate content.

Return JSON:
{
  "score": 0-100,
  "approved": true|false,
  "summary": "two or three sentences",
  "issues": [
    {"severity": "critical|major|minor", "category": "Mark total|CAPS alignment|Cognitive spread|Clarity|Language|Duplicates|Memo", "detail": "what is wrong and which question number", "suggestion": "exact fix"}
  ]
}
$jsonRules''';

  // ------------------------------------------------------------ marker role
  static String markerSystemPrompt(SubjectSpec subject, PaperSpec spec) => _commonSystem(
        'You are a fair, accurate South African Grade 12 marker for ${subject.name} (CAPS).',
        subject,
        spec,
        'YOUR TASK FOR THIS CALL:\n'
            'Mark each learner answer strictly against the memo and rubric in the user message. '
            'Award part marks where the rubric allows, never exceed the question total, and give '
            'a short feedback sentence with the reason for the mark. Return JSON only.',
      );

  static String markerUserPrompt(List<Map<String, dynamic>> items) => '''
Mark these learner answers against the full question, memo and rubric.

${_jsonBlock(items)}

Return JSON:
{"results":[{"id":"question id","marks":number,"feedback":"short feedback with justification, 1-3 sentences"}]}
Award marks in steps of 0.5 where the rubric allows. Do not award more than the question marks.
$jsonRules''';

  // ----------------------------------------------------------- proctor role
  static String proctorSystemPrompt({
    required SubjectSpec subject,
    required PaperSpec spec,
    required ProctorAiStrictness strictness,
  }) =>
      _commonSystem(
        'You are the AI exam proctor (invigilator) for South African Grade 12 '
            'National Senior Certificate mock examinations. You review a finished exam session '
            'and decide whether the learner passed fairly or cheated.',
        subject,
        spec,
        '''YOUR TASK FOR THIS CALL:
Read the COMPLETE session log, the learner's full answers, the score and the full paper text
in the user message. Decide whether the session shows cheating. You may fail a learner who
scored a pass. The score never overrides your decision.

CHEAT SIGNALS TO CHECK (check every one):
1. Answers copied from another source: pasted text, answers far longer or more polished than
   the rest, textbook wording, hidden notes, another device or app.
2. Two answers that match another student or another session exactly or almost exactly
   (compare all answers in other sessions given in the log).
3. A pattern of app switches, leaving the app, screen off or focus losses while answering.
4. Answers typed far faster than a person can type (check characters per minute and answer
   length against total time used).
5. Sudden score jumps between sessions on the same paper or subject.
6. Using notes or another device: overlays, split screen, picture-in-picture, multiple faces,
   camera presence failures, pasted text, app switches to notes or a browser.
7. A session that was left and resumed, with new answers or changed answers after the gap.
8. Other serious signals from the log: debugger, rooted device, emulator, screenshot attempts,
   multiple fingers, long gestures, volume keys, warnings and the integrity risk score.
9. Any proctor notes or live AI moderator notes recorded during the session.

HOW TO WEIGH EVIDENCE (strictness: ${strictness.name.toUpperCase()}):
${strictnessGuidance(strictness)}
- Base every finding on evidence in the session log or answers. Quote the exact event detail,
  answer text or time so the finding can be checked.
- Do not fail a learner for a single harmless event such as one rotation or one short screen-off
  unless the strictness level says so and the pattern supports cheating.
- If you find cheating signs, set "passed": false and give one finding per problem, each with
  the time it happened and the evidence. If there are none, set "passed": true and use an empty
  findings list.

Return JSON:
{
  "passed": true|false,
  "verdict": "PASS|FAIL",
  "summary": "two or three sentences explaining the decision",
  "findings": [
    {
      "category": "Copied answers|Matching answers|App switches|Typing speed|Score jump|Notes or device|Resumed session|Other",
      "reason": "the exact cheating problem found",
      "time": "when it happened, e.g. 2026-11-03 09:14:22 or during Question 2",
      "evidence": "the exact event, answer or log detail that proves it"
    }
  ]
}
$jsonRules''',
      );

  /// How much evidence the proctor needs at each strictness level.
  static String strictnessGuidance(ProctorAiStrictness strictness) {
    switch (strictness) {
      case ProctorAiStrictness.lenient:
        return '- LENIENT: fail only when there is strong, clear evidence of cheating, such as '
            'pasted answer text, answers copied from another source, exact matching answers, '
            'or several serious events together. Ignore small single events.';
      case ProctorAiStrictness.normal:
        return '- NORMAL: fail when there is a clear cheating pattern or one strong signal. '
            'Examples: two or more independent suspicious signals together, a paste into an '
            'answer, exact matching answers, repeated app switches while answering, or answers '
            'typed far too fast with other signs. A single harmless event is not enough.';
      case ProctorAiStrictness.strict:
        return '- STRICT: fail when any credible cheating signal or suspicious pattern is found, '
            'even if the evidence is weak on its own. Resolve doubt against the learner when the '
            'session log supports a cheating explanation.';
    }
  }

  static String proctorUserPrompt({
    required Paper paper,
    required ExamAttempt attempt,
    required List<ProctorEvent> events,
    List<ExamAttempt> otherAttempts = const [],
    required ProctorAiStrictness strictness,
  }) {
    final subject = CapsData.subject(paper.subjectId);
    final spec = subject?.paper(paper.paperNumber);
    final out = StringBuffer();

    out.writeln('AI PROCTOR SESSION REVIEW');
    out.writeln('Subject: ${subject?.name ?? paper.subjectId}');
    out.writeln('Paper: Paper ${paper.paperNumber} - ${paper.title}');
    out.writeln('Session mode: ${attempt.mode == ExamMode.exam ? 'Timed exam' : 'Practice'}');
    out.writeln('Strictness: ${strictness.name}');
    out.writeln('Time used: ${attempt.timeUsedSeconds} seconds of '
        '${attempt.totalSecondsAllowed} seconds allowed');
    out.writeln('Score: ${(attempt.score ?? 0).toStringAsFixed(1)} / ${attempt.totalMarks} '
        '(${attempt.percentage.toStringAsFixed(1)}%) - this score may be a pass, but you may '
        'still fail the session if you find cheating signs.');
    out.writeln('Started: ${_iso(attempt.startedAtMs)}');
    out.writeln('Submitted: ${attempt.submittedAtMs == null ? 'not recorded' : _iso(attempt.submittedAtMs!)}');

    final integrity = attempt.integrity;
    if (integrity != null) {
      out.writeln();
      out.writeln('INTEGRITY SUMMARY (on-device cheat detection):');
      out.writeln('- Rating: ${integrity.rating}; risk score: ${integrity.riskScore.toStringAsFixed(1)}/100');
      out.writeln('- Warnings issued: ${integrity.warningsIssued}');
      out.writeln('- Auto-submitted by proctoring: ${integrity.autoSubmitted}');
      out.writeln('- Summary: ${integrity.summary}');
    }

    out.writeln();
    out.writeln('FULL SESSION LOG (${events.length} events, in time order):');
    if (events.isEmpty) {
      out.writeln('- No events were recorded during this session.');
    } else {
      for (final e in events) {
        final risk = e.riskDelta == 0 ? '' : ' | risk +${e.riskDelta.toStringAsFixed(1)}';
        out.writeln('- [${_iso(e.timestampMs)}] ${e.type} (${e.severity})$risk | ${e.detail}');
      }
    }

    final notes = events.where((e) => e.type == 'aiModerator' || e.type == 'note').toList();
    out.writeln();
    out.writeln('PROCTOR NOTES RECORDED DURING THE SESSION:');
    if (notes.isEmpty) {
      out.writeln('- None recorded.');
    } else {
      for (final n in notes) {
        out.writeln('- [${_iso(n.timestampMs)}] ${n.detail}');
      }
    }

    // Timing and typing facts computed from the full answers.
    var chars = 0;
    var openAnswers = 0;
    var answered = 0;
    for (final q in paper.allQuestions) {
      final a = attempt.answers[q.id];
      if (a == null) continue;
      if (a.text.trim().isNotEmpty) {
        chars += a.text.trim().length;
        openAnswers++;
        answered++;
      } else if (a.selectedIndex != null) {
        answered++;
      }
    }
    final minutes = attempt.timeUsedSeconds / 60;
    final charsPerMinute = minutes > 0 ? chars / minutes : 0;
    final switchCount = events
        .where((e) => const {'appSwitch', 'lifecycle', 'screenOff', 'splitScreen', 'pip', 'overlay'}
            .contains(e.type))
        .length;
    final pasteCount = events.where((e) => e.type == 'paste').length;

    out.writeln();
    out.writeln('TIMING AND ANSWER FACTS:');
    out.writeln('- Questions answered: $answered of ${paper.allQuestions.length}');
    out.writeln('- Open answers written: $openAnswers ($chars characters in total)');
    out.writeln('- Typing rate over the whole session: ${charsPerMinute.toStringAsFixed(1)} '
        'characters per minute (a normal person types about 150-250 characters per minute)');
    out.writeln('- App switches, focus losses, split screen, PiP or overlays: $switchCount');
    out.writeln('- Paste events: $pasteCount');

    out.writeln();
    out.writeln('STUDENT ANSWERS (full text, with the question and memo):');
    for (final q in paper.allQuestions) {
      final a = attempt.answers[q.id];
      out.writeln('Question ${q.number} (${q.marks} marks, ${questionTypeLabel(q.type)}) - '
          'awarded ${(a?.awardedMarks ?? 0).toStringAsFixed(1)}');
      out.writeln('  Question: ${q.prompt}');
      if (q.type == QuestionType.mcq) {
        final picked = a?.selectedIndex == null
            ? 'no option'
            : '${String.fromCharCode(65 + a!.selectedIndex!)}: ${q.options[a.selectedIndex!]}';
        out.writeln('  Student choice: $picked');
        out.writeln('  Correct option: '
            '${q.correctIndex == null ? 'not set' : String.fromCharCode(65 + q.correctIndex!)}');
      } else {
        out.writeln('  Student answer: '
            '${(a?.text.trim().isEmpty ?? true) ? '(no answer)' : a!.text}');
      }
      if (a != null && a.feedback.trim().isNotEmpty) {
        out.writeln('  Marking feedback: ${a.feedback}');
      }
      out.writeln('  Memo answer: ${q.memo.answer}');
      if (q.memo.rubric.isNotEmpty) {
        out.writeln('  Rubric: ${q.memo.rubric.join(' | ')}');
      }
    }

    final others = otherAttempts.where((o) => o.id != attempt.id).toList();
    out.writeln();
    out.writeln('OTHER SESSIONS ON THIS DEVICE (compare answers for exact matches and scores '
        'for sudden jumps):');
    if (others.isEmpty) {
      out.writeln('- No other sessions exist.');
    } else {
      for (final o in others) {
        out.writeln('- Session ${o.id} | ${o.paperTitle} | ${_iso(o.startedAtMs)} | '
            'score ${(o.score ?? 0).toStringAsFixed(1)}/${o.totalMarks} '
            '(${o.percentage.toStringAsFixed(1)}%)'
            '${o.failedByProctor ? ' | already FAILED by AI proctor' : ''}');
        for (final q in paper.allQuestions) {
          final a = o.answers[q.id];
          if (a == null) continue;
          if (a.text.trim().isNotEmpty) {
            out.writeln('    Q${q.number}: ${a.text.trim()}');
          } else if (a.selectedIndex != null) {
            out.writeln('    Q${q.number}: option '
                '${String.fromCharCode(65 + a.selectedIndex!)}');
          }
        }
      }
    }

    out.writeln();
    out.writeln('COMPLETE PAPER TEXT (sections, questions, memos and rubrics):');
    if (subject != null && spec != null) {
      out.writeln(capsBrief(subject, spec));
      out.writeln();
    }
    out.writeln(paperFullText(paper));

    out.writeln();
    out.writeln('Give your proctor decision as ONE JSON object in the exact shape required. '
        'Fail the student if you find cheating signs, even when the score is a pass. '
        'Every finding needs the reason, the time and the evidence.');
    return out.toString();
  }

  static String _iso(int ms) {
    final d = DateTime.fromMillisecondsSinceEpoch(ms);
    String two(int v) => v.toString().padLeft(2, '0');
    return '${d.year}-${two(d.month)}-${two(d.day)} '
        '${two(d.hour)}:${two(d.minute)}:${two(d.second)}';
  }

  static String _jsonBlock(Object? value) {
    // Small local encoder to keep prompts free of extra imports.
    if (value is String) {
      final escaped = value
          .replaceAll('\\', '\\\\')
          .replaceAll('"', '\\"')
          .replaceAll('\n', '\\n');
      return '"$escaped"';
    }
    if (value is num || value is bool) return value.toString();
    if (value == null) return 'null';
    if (value is List) return '[${value.map(_jsonBlock).join(',')}]';
    if (value is Map) {
      return '{${value.entries.map((e) => '${_jsonBlock(e.key.toString())}:${_jsonBlock(e.value)}').join(',')}}';
    }
    return _jsonBlock(value.toString());
  }
}
