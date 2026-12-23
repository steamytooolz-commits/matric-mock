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
  AiException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Minimal OpenAI-compatible client. Works with keyless endpoints too.
class AiClient {
  AiClient({required this.baseUrl, required this.apiKey, http.Client? httpClient})
      : _http = httpClient ?? http.Client();

  final String baseUrl;
  final String apiKey;
  final http.Client _http;

  static const _timeout = Duration(seconds: 150);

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

  Future<String> complete({
    required String model,
    required List<AiMessage> messages,
    double temperature = 0.6,
    int maxTokens = 4096,
    bool jsonMode = false,
  }) async {
    if (_normalisedBase.isEmpty) {
      throw AiException('No AI base URL set. Add one in Settings.');
    }
    final body = <String, dynamic>{
      'model': model,
      'messages': messages.map((m) => m.toJson()).toList(),
      'temperature': temperature,
      'max_tokens': maxTokens,
      'stream': false,
    };
    if (jsonMode) {
      body['response_format'] = {'type': 'json_object'};
    }

    http.Response response;
    try {
      response = await _http
          .post(_endpoint('chat/completions'), headers: _headers, body: jsonEncode(body))
          .timeout(_timeout);
    } on TimeoutException {
      throw AiException('The AI endpoint did not answer in time. Try again.');
    } catch (e) {
      throw AiException('Could not reach the AI endpoint: $e');
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      var detail = response.body;
      if (detail.length > 400) detail = '${detail.substring(0, 400)}...';
      throw AiException('AI error ${response.statusCode}: $detail');
    }

    try {
      final decoded = jsonDecode(response.body);
      final choices = decoded['choices'];
      if (choices is List && choices.isNotEmpty) {
        final message = choices.first['message'];
        if (message is Map && message['content'] != null) {
          final content = message['content'];
          if (content is String && content.trim().isNotEmpty) return content;
          if (content is List) {
            return content
                .whereType<Map>()
                .map((part) => part['text']?.toString() ?? '')
                .join()
                .trim();
          }
        }
        final text = choices.first['text'];
        if (text is String) return text;
      }
      throw AiException('The AI response had no message content.');
    } on AiException {
      rethrow;
    } catch (e) {
      throw AiException('Could not read the AI response: $e');
    }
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
