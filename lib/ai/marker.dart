import 'dart:convert';
import 'dart:math';

import '../data/models.dart';
import '../data/paper_validator.dart';
import '../data/settings.dart';
import 'ai_client.dart';
import 'thinking.dart';

class MarkOutcome {
  const MarkOutcome(this.marks, this.feedback, {this.ai = false});

  final double marks;
  final String feedback;
  final bool ai;
}

/// Marks answers. MCQ is exact. Open answers use an offline key-term estimate
/// or the AI marker when the learner asks for it.
class MarkerService {
  MarkerService(this._client, this._settings);

  final AiClient _client;
  final AppSettings _settings;

  static const _stopWords = {
    'the', 'and', 'for', 'that', 'with', 'this', 'from', 'have', 'are', 'was', 'were', 'will',
    'your', 'you', 'not', 'but', 'can', 'has', 'had', 'they', 'them', 'their', 'there', 'which',
    'what', 'when', 'who', 'how', 'why', 'into', 'than', 'then', 'also', 'such', 'each', 'more',
    'most', 'some', 'any', 'all', 'one', 'two', 'three', 'mark', 'marks', 'answer', 'question',
    'must', 'should', 'would', 'could', 'about', 'because', 'been', 'being', 'does', 'did',
  };

  static Set<String> _keywords(String text) {
    final words = text
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9\s]'), ' ')
        .split(RegExp(r'\s+'))
        .where((w) => w.length >= 4 && !_stopWords.contains(w));
    return words.toSet();
  }

  /// Offline estimate for an open answer, based on memo key terms.
  static MarkOutcome estimate(QuestionItem q, AnswerRecord answer) {
    if (q.type == QuestionType.mcq) {
      final correct = answer.selectedIndex != null && answer.selectedIndex == q.correctIndex;
      return MarkOutcome(
        correct ? q.marks.toDouble() : 0,
        correct ? 'Correct.' : 'Incorrect. The memo answer is option ${(q.correctIndex ?? 0) + 1}.',
      );
    }
    final text = answer.text.trim();
    if (text.isEmpty) return const MarkOutcome(0, 'No answer given.');
    if (q.marks <= 0) return const MarkOutcome(0, '');

    final memoKeywords = _keywords('${q.memo.answer} ${q.memo.rubric.join(' ')}');
    if (memoKeywords.isEmpty) {
      return MarkOutcome(
        (q.marks * 0.5).clamp(0, q.marks.toDouble()),
        'No key terms in the memo. Adjust the mark manually.',
      );
    }
    final answerWords = _keywords(text);
    var hits = 0;
    for (final key in memoKeywords) {
      if (answerWords.contains(key)) {
        hits++;
      } else if (key.length >= 6 && answerWords.any((w) => w.startsWith(key.substring(0, 5)))) {
        hits++;
      }
    }
    final needed = min(memoKeywords.length, max(3, q.marks));
    var ratio = hits / needed;
    if (text.split(RegExp(r'\s+')).length < 4) ratio *= 0.5;
    final raw = (ratio.clamp(0.0, 1.0) * q.marks * 1.1);
    final rounded = (raw * 2).round() / 2;
    final marks = rounded.clamp(0.0, q.marks.toDouble());
    return MarkOutcome(
      marks,
      'Offline estimate from key terms in the memo ($hits of $needed key ideas found). '
      'Use AI marking or adjust the mark manually for a precise score.',
    );
  }

  /// Marks all answered open questions with the AI marker.
  Future<Map<String, MarkOutcome>> aiMark(
    Paper paper,
    Map<String, AnswerRecord> answers, {
    ThinkingTracker? tracker,
  }) async {
    final t = tracker;
    final items = <Map<String, dynamic>>[];
    final byId = <String, QuestionItem>{};
    for (final q in paper.allQuestions) {
      final a = answers[q.id];
      if (a == null) continue;
      if (q.type == QuestionType.mcq) continue;
      if (a.text.trim().isEmpty) continue;
      byId[q.id] = q;
      items.add({
        'id': q.id,
        'number': q.number,
        'marks': q.marks,
        'question': q.prompt,
        'memo': q.memo.answer,
        'rubric': q.memo.rubric,
        'learnerAnswer': a.text,
      });
    }
    if (items.isEmpty) {
      t?.finish(
        status: GenerationStatus.complete,
        summary: 'No open answers needed AI marking.',
      );
      return {};
    }

    t?.setStage(GenStage.marking, note: '${items.length} answers against the memo');
    t?.addCheck(GenCheck(
      name: 'Answers sent to the marker',
      kind: 'structure',
      passed: true,
      detail: '${items.length} open answers',
    ));
    t?.countRequest();

    final raw = await _client.stream(
      model: _settings.markerModel,
      timeout: t == null
          ? const Duration(seconds: 150)
          : (Duration(seconds: t.remainingSeconds) < const Duration(seconds: 150)
              ? Duration(seconds: t.remainingSeconds)
              : const Duration(seconds: 150)),
      shouldStop: () => t?.expired ?? false,
      onText: t?.pushText,
      onReasoning: t?.pushReasoning,
      onUsage: (prompt, completion) => t?.addUsage(prompt: prompt, completion: completion),
      onRetry: (attempt, reason) => t?.noteRetry(reason),
      messages: [
        const AiMessage(
          'system',
          'You are a fair, accurate South African Grade 12 marker. You mark strictly '
              'against the memo and rubric, award part marks, and never exceed the '
              'question total. Answer with JSON only.',
        ),
        AiMessage(
          'user',
          'Mark these learner answers against the memo.\n\n'
              '${jsonEncode(items)}\n\n'
              'Return JSON: {"results":[{"id":"question id","marks":number,"feedback":"short '
              'feedback with justification, 1-3 sentences"}]}. Award marks in steps of 0.5 '
              'where the rubric allows. JSON only.',
        ),
      ],
      temperature: 0.1,
      maxTokens: 4096,
      jsonMode: true,
    );

    t?.setStage(GenStage.checkingMarks, note: 'Reading the marked script');
    final json = PaperValidator.extractJson(raw.text);
    final results = json['results'];
    final out = <String, MarkOutcome>{};
    if (results is List) {
      for (final rawResult in results.whereType<Map>()) {
        final id = rawResult['id']?.toString();
        if (id == null) continue;
        final q = byId[id];
        if (q == null) continue;
        final marks = rawResult['marks'] is num ? (rawResult['marks'] as num).toDouble() : 0.0;
        out[id] = MarkOutcome(
          marks.clamp(0.0, q.marks.toDouble()),
          (rawResult['feedback'] ?? '').toString(),
          ai: true,
        );
      }
    }

    t?.addCheck(GenCheck(
      name: 'Marker covered every answer',
      kind: 'memo',
      passed: out.length == items.length,
      detail: '${out.length} of ${items.length} answers marked',
    ));
    t?.finish(
      status: out.isEmpty ? GenerationStatus.partial : GenerationStatus.complete,
      summary: out.isEmpty
          ? 'The marker returned no marks. Your existing marks were kept.'
          : 'Marked ${out.length} open answers. Every mark can still be changed.',
    );
    return out;
  }
}
