import 'dart:convert';

import '../data/models.dart';
import '../data/paper_validator.dart';
import '../data/settings.dart';
import 'ai_client.dart';

class LiveAssessment {
  const LiveAssessment({required this.message, required this.riskNote, required this.action});

  /// Short message that can be shown to the learner.
  final String message;

  /// Short note for the integrity timeline.
  final String riskNote;

  /// calm, warn, flag or terminate.
  final String action;
}

/// Live Exam Moderator: reads the cheat-detection event stream and gives a
/// short real-time risk assessment. Uses the cheap live model.
class LiveModeratorService {
  LiveModeratorService(this._client, this._settings);

  final AiClient _client;
  final AppSettings _settings;

  Future<LiveAssessment?> assess({
    required String subjectName,
    required double risk,
    required List<ProctorEvent> recentEvents,
    required String trigger,
  }) async {
    if (recentEvents.isEmpty) return null;
    final events = recentEvents
        .take(12)
        .map((e) => {
              'time': DateTime.fromMillisecondsSinceEpoch(e.timestampMs).toIso8601String(),
              'type': e.type,
              'severity': e.severity,
              'detail': e.detail,
            })
        .toList();
    try {
      final raw = await _client.complete(
        model: _settings.liveModel,
        messages: [
          const AiMessage(
            'system',
            'You are a live exam invigilator for a South African Grade 12 mock exam. '
                'You receive cheat-detection events and a risk score (0-100). You give '
                'a short, calm, fair assessment. Never accuse without evidence. Answer '
                'with JSON only.',
          ),
          AiMessage(
            'user',
            'Subject: $subjectName\nRisk score: ${risk.toStringAsFixed(0)}/100\n'
                'Trigger event: $trigger\nRecent events:\n${jsonEncode(events)}\n\n'
                'Return JSON: {"message":"one short sentence to show the learner (max 20 words)",'
                '"riskNote":"one short note for the integrity log (max 25 words)",'
                '"action":"calm|warn|flag|terminate"}. '
                'Use "calm" for low risk, "warn" for a clear warning, "flag" for suspicious '
                'patterns and "terminate" only for critical risk. JSON only.',
          ),
        ],
        temperature: 0.2,
        maxTokens: 220,
        jsonMode: true,
      );
      final json = PaperValidator.extractJson(raw);
      final action = (json['action'] ?? 'calm').toString().toLowerCase();
      return LiveAssessment(
        message: (json['message'] ?? '').toString().trim(),
        riskNote: (json['riskNote'] ?? '').toString().trim(),
        action: const {'calm', 'warn', 'flag', 'terminate'}.contains(action) ? action : 'calm',
      );
    } on AiException {
      return null;
    } on FormatException {
      return null;
    }
  }
}
