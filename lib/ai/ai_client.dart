import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

class AiMessage {
  const AiMessage(this.role, this.content);

  final String role;
  final String content;

  Map<String, String> toJson() => {'role': role, 'content': content};
}

class AiException implements Exception {
  AiException(this.message, {this.retryable = false});

  final String message;
  final bool retryable;

  @override
  String toString() => message;
}

/// One answer from the endpoint.
class AiResult {
  const AiResult({
    required this.text,
    this.reasoning = '',
    this.promptTokens = 0,
    this.completionTokens = 0,
    this.model = '',
    this.streamed = false,
    this.requests = 1,
    this.retries = 0,
    this.truncated = false,
  });

  final String text;
  final String reasoning;
  final int promptTokens;
  final int completionTokens;
  final String model;
  final bool streamed;
  final int requests;
  final int retries;

  /// True when the answer stopped early (timeout or budget) and [text] is only
  /// the part that arrived.
  final bool truncated;

  bool get hasText => text.trim().isNotEmpty;

  int get totalTokens => promptTokens + completionTokens;
}

/// Minimal OpenAI-compatible client. Works with keyless endpoints too.
///
/// Uses server-sent events when the endpoint supports them, so the screen can
/// show live text, and reads `reasoning` / `reasoning_content` when a provider
/// sends it. Falls back to a normal JSON answer when streaming is not offered.
class AiClient {
  AiClient({
    required this.baseUrl,
    required this.apiKey,
    http.Client? httpClient,
    this.requestTimeout = const Duration(seconds: 150),
    this.maxRetries = 2,
  }) : _http = httpClient ?? http.Client();

  final String baseUrl;
  final String apiKey;
  final Duration requestTimeout;
  final int maxRetries;
  final http.Client _http;

  String get _normalisedBase {
    var base = baseUrl.trim();
    while (base.endsWith('/')) {
      base = base.substring(0, base.length - 1);
    }
    return base;
  }

  Uri _endpoint(String path) {
    final base = _normalisedBase;
    if (base.endsWith('/chat/completions') && path == 'chat/completions') {
      return Uri.parse(base);
    }
    return Uri.parse('$base/$path');
  }

  Map<String, String> get _headers {
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };
    final key = apiKey.trim();
    if (key.isNotEmpty && key.toLowerCase() != 'none' && key.toLowerCase() != 'placeholder') {
      headers['Authorization'] = 'Bearer $key';
    }
    return headers;
  }

  Map<String, dynamic> _body({
    required String model,
    required List<AiMessage> messages,
    double temperature = 0.6,
    int maxTokens = 4096,
    bool jsonMode = false,
    bool stream = false,
  }) {
    final body = <String, dynamic>{
      'model': model,
      'messages': messages.map((m) => m.toJson()).toList(),
      'temperature': temperature,
      'max_tokens': maxTokens,
      'stream': stream,
    };
    if (jsonMode) {
      body['response_format'] = {'type': 'json_object'};
    }
    if (stream) {
      // Ask for token counts at the end of the stream. Endpoints that do not
      // know this field ignore it.
      body['stream_options'] = {'include_usage': true};
    }
    return body;
  }

  /// Streams one completion. [onText] gets content deltas and [onReasoning]
  /// gets provider reasoning deltas. Retries on timeouts, 429 and 5xx while
  /// nothing has arrived yet.
  Future<AiResult> stream({
    required String model,
    required List<AiMessage> messages,
    double temperature = 0.6,
    int maxTokens = 4096,
    bool jsonMode = false,
    Duration? timeout,
    int? maxRetriesOverride,
    bool Function()? shouldStop,
    void Function(String delta)? onText,
    void Function(String delta)? onReasoning,
    void Function(int attempt, String reason)? onRetry,
    void Function(int prompt, int completion)? onUsage,
  }) async {
    if (_normalisedBase.isEmpty) {
      throw AiException('No AI base URL set. Add one in Settings.');
    }
    final limit = timeout ?? requestTimeout;
    final retriesAllowed = (maxRetriesOverride ?? maxRetries).clamp(0, 5);

    var attempt = 0;
    AiException? lastError;
    while (attempt <= retriesAllowed) {
      if (shouldStop?.call() == true) {
        return AiResult(text: '', model: model, requests: attempt, retries: attempt);
      }
      attempt++;
      final buffer = StringBuffer();
      final reasoning = StringBuffer();
      var promptTokens = 0;
      var completionTokens = 0;
      var streamed = false;

      try {
        final result = await _one(
          model: model,
          messages: messages,
          temperature: temperature,
          maxTokens: maxTokens,
          jsonMode: jsonMode,
          timeout: limit,
          shouldStop: shouldStop,
          onText: (delta) {
            buffer.write(delta);
            onText?.call(delta);
          },
          onReasoning: (delta) {
            reasoning.write(delta);
            onReasoning?.call(delta);
          },
          onUsage: (p, c) {
            promptTokens = p;
            completionTokens = c;
            onUsage?.call(p, c);
          },
          streamedFlag: () => streamed = true,
        );
        return AiResult(
          text: buffer.isNotEmpty ? buffer.toString() : result.text,
          reasoning: reasoning.isNotEmpty
              ? reasoning.toString()
              : (result.reasoning.isNotEmpty ? result.reasoning : ''),
          promptTokens: promptTokens != 0 ? promptTokens : result.promptTokens,
          completionTokens: completionTokens != 0 ? completionTokens : result.completionTokens,
          model: result.model.isEmpty ? model : result.model,
          streamed: streamed || result.streamed,
          requests: attempt,
          retries: attempt - 1,
        );
      } on AiException catch (e) {
        lastError = e;
        final partialText = buffer.toString();
        if (!e.retryable || attempt > retriesAllowed) {
          if (partialText.trim().isNotEmpty) {
            return AiResult(
              text: partialText,
              reasoning: reasoning.toString(),
              promptTokens: promptTokens,
              completionTokens: completionTokens,
              model: model,
              streamed: streamed,
              requests: attempt,
              retries: attempt - 1,
              truncated: true,
            );
          }
          rethrow;
        }
        if (partialText.trim().isNotEmpty) {
          // Do not restart a half-written answer: keep it and let the caller
          // repair or salvage it.
          return AiResult(
            text: partialText,
            reasoning: reasoning.toString(),
            promptTokens: promptTokens,
            completionTokens: completionTokens,
            model: model,
            streamed: streamed,
            requests: attempt,
            retries: attempt - 1,
            truncated: true,
          );
        }
        onRetry?.call(attempt, e.message);
        await Future<void>.delayed(Duration(milliseconds: 700 * attempt));
      }
    }
    throw lastError ?? AiException('The AI endpoint did not answer.');
  }

  Future<AiResult> _one({
    required String model,
    required List<AiMessage> messages,
    required double temperature,
    required int maxTokens,
    required bool jsonMode,
    required Duration timeout,
    required bool Function()? shouldStop,
    required void Function(String) onText,
    required void Function(String) onReasoning,
    required void Function(int, int) onUsage,
    required void Function() streamedFlag,
  }) async {
    final request = http.Request('POST', _endpoint('chat/completions'))
      ..headers.addAll(_headers)
      ..body = jsonEncode(_body(
        model: model,
        messages: messages,
        temperature: temperature,
        maxTokens: maxTokens,
        jsonMode: jsonMode,
        stream: true,
      ));

    http.StreamedResponse response;
    try {
      response = await _http.send(request).timeout(timeout);
    } on TimeoutException {
      throw AiException(
        'No answer within ${timeout.inSeconds} s. The endpoint is slow or busy.',
        retryable: true,
      );
    } catch (e) {
      throw AiException('Could not reach the AI endpoint: $e', retryable: true);
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      var detail = await response.stream.bytesToString();
      if (detail.length > 400) detail = '${detail.substring(0, 400)}...';
      throw AiException(
        'AI error ${response.statusCode}: $detail',
        retryable: response.statusCode == 429 || response.statusCode >= 500,
      );
    }

    final contentType = response.headers['content-type'] ?? '';
    final isEventStream = contentType.contains('event-stream');
    if (!isEventStream) {
      // Endpoint answered with a normal JSON body.
      final raw = await response.stream.bytesToString().timeout(timeout);
      return _parseWholeBody(raw, model);
    }

    streamedFlag();
    final text = StringBuffer();
    var promptTokens = 0;
    var completionTokens = 0;

    final lines = response.stream
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .timeout(timeout, onTimeout: (sink) {
          throw TimeoutException('stream timeout');
        });

    try {
      await for (final line in lines) {
        if (shouldStop?.call() == true) break;
        if (line.isEmpty || !line.startsWith('data:')) continue;
        final payload = line.substring(5).trim();
        if (payload == '[DONE]') break;
        Map<String, dynamic> json;
        try {
          final decoded = jsonDecode(payload);
          if (decoded is! Map) continue;
          json = decoded.cast<String, dynamic>();
        } catch (_) {
          continue;
        }
        final usage = json['usage'];
        if (usage is Map) {
          final p = usage['prompt_tokens'];
          final c = usage['completion_tokens'];
          if (p is num) promptTokens = p.round();
          if (c is num) completionTokens = c.round();
          onUsage(promptTokens, completionTokens);
        }
        final choices = json['choices'];
        if (choices is! List || choices.isEmpty) continue;
        final choice = choices.first;
        if (choice is! Map) continue;
        final delta = choice['delta'] ?? choice['message'];
        if (delta is! Map) continue;

        final reasoningDelta = delta['reasoning_content'] ?? delta['reasoning'];
        if (reasoningDelta is String && reasoningDelta.isNotEmpty) {
          onReasoning(reasoningDelta);
        }
        final content = delta['content'];
        final piece = _contentToString(content);
        if (piece.isNotEmpty) {
          text.write(piece);
          onText(piece);
        }
      }
    } on TimeoutException {
      throw AiException(
        'The answer stopped after ${timeout.inSeconds} s. Keeping what arrived.',
        retryable: true,
      );
    } on AiException {
      rethrow;
    } catch (e) {
      throw AiException('The stream broke: $e', retryable: true);
    }

    // Reasoning deltas were already sent to onReasoning; the caller records
    // them on the tracker so nothing is duplicated here.
    return AiResult(
      text: text.toString(),
      promptTokens: promptTokens,
      completionTokens: completionTokens,
      model: model,
      streamed: true,
      requests: 1,
    );
  }

  AiResult _parseWholeBody(String raw, String model) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) {
        throw AiException('The AI response is not a JSON object.');
      }
      final usage = decoded['usage'];
      var promptTokens = 0;
      var completionTokens = 0;
      if (usage is Map) {
        promptTokens = (usage['prompt_tokens'] as num?)?.round() ?? 0;
        completionTokens = (usage['completion_tokens'] as num?)?.round() ?? 0;
      }
      final choices = decoded['choices'];
      if (choices is List && choices.isNotEmpty) {
        final choice = choices.first;
        final message = choice is Map ? choice['message'] : null;
        final map = message is Map ? message : (choice is Map ? choice : null);
        if (map is Map) {
          final content = _contentToString(map['content']);
          final reasoning = _contentToString(map['reasoning_content'] ?? map['reasoning']);
          if (content.trim().isNotEmpty || reasoning.trim().isNotEmpty) {
            return AiResult(
              text: content,
              reasoning: reasoning,
              promptTokens: promptTokens,
              completionTokens: completionTokens,
              model: (decoded['model'] ?? model).toString(),
            );
          }
        }
        final text = choice is Map ? choice['text'] : null;
        if (text is String && text.trim().isNotEmpty) {
          return AiResult(
            text: text,
            promptTokens: promptTokens,
            completionTokens: completionTokens,
            model: model,
          );
        }
      }
      throw AiException('The AI response had no message content.');
    } on AiException {
      rethrow;
    } catch (e) {
      throw AiException('Could not read the AI response: $e');
    }
  }

  String _contentToString(dynamic content) {
    if (content == null) return '';
    if (content is String) return content;
    if (content is List) {
      return content
          .whereType<Map>()
          .map((part) => (part['text'] ?? part['content'] ?? '').toString())
          .join();
    }
    return content.toString();
  }

  /// Non-streaming helper kept for the existing callers.
  Future<String> complete({
    required String model,
    required List<AiMessage> messages,
    double temperature = 0.6,
    int maxTokens = 4096,
    bool jsonMode = false,
    Duration? timeout,
  }) async {
    final result = await stream(
      model: model,
      messages: messages,
      temperature: temperature,
      maxTokens: maxTokens,
      jsonMode: jsonMode,
      timeout: timeout,
    );
    if (!result.hasText) {
      throw AiException('The AI response had no message content.');
    }
    return result.text;
  }

  Future<List<String>> listModels() async {
    if (_normalisedBase.isEmpty) {
      throw AiException('No AI base URL set. Add one in Settings.');
    }
    http.Response response;
    try {
      response = await _http
          .get(_endpoint('models'), headers: _headers)
          .timeout(const Duration(seconds: 45));
    } on TimeoutException {
      throw AiException('The model list request timed out.');
    } catch (e) {
      throw AiException('Could not reach the endpoint: $e');
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw AiException('Could not load models (${response.statusCode}).');
    }
    try {
      final decoded = jsonDecode(response.body);
      final data = decoded['data'];
      if (data is! List) throw AiException('Unexpected model list format.');
      final models = data
          .whereType<Map>()
          .map((m) => (m['id'] ?? '').toString())
          .where((id) => id.isNotEmpty)
          .toList()
        ..sort();
      return models;
    } catch (e) {
      throw AiException('Could not read the model list: $e');
    }
  }

  void close() => _http.close();
}
