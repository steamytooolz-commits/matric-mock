import 'package:flutter/foundation.dart';

import '../core/utils.dart';
import '../data/models.dart';
import '../state/providers.dart';
import 'ai_client.dart';
import 'thinking.dart';

class ReviewerService {
  ReviewerService(this._client, this._settings);

  final AiClient _client;
  final dynamic _settings;

  Future<ModerationReport> review({
    required Paper paper,
    required PaperSpec spec,
    required SubjectSpec subject,
    ThinkingTracker? tracker,
  }) async {
    final prompt = _buildPrompt(paper, spec, subject);
    try {
      final result = await _client.stream(
        model: _settings.reviewerModel,
        messages: [AiMessage('user', prompt)],
        onText: tracker?.pushText,
        onReasoning: tracker?.pushReasoning,
      );
      final parsed = _parse(result.text);
      tracker?.addUsage(prompt: result.promptTokens, completion: result.completionTokens);
      return parsed;
    } on AiException {
      rethrow;
    } on FormatException {
      rethrow;
    } catch (e) {
      throw AiException('Reviewer failed: $e');
    }
  }

  String _buildPrompt(Paper paper, PaperSpec spec, SubjectSpec subject) {
    return 'Review this generated exam paper. Respond with JSON only.\n'
        'Paper: ${paper.title}\nSubject: ${subject.name}\n'
        'Marks: ${paper.computedMarks}/${spec.totalMarks}';
  }

  ModerationReport _parse(String text) {
    final json = PaperValidator.extractJson(text);
    return ModerationReport.fromJson(json);
  }
}
