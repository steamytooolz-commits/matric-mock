import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:matric_mock/ai/ai_client.dart';
import 'package:matric_mock/ai/web_search.dart';

class FakeWebSearchClient extends WebSearchClient {
  const FakeWebSearchClient();

  @override
  String get providerName => 'fake';

  @override
  Future<List<WebSearchResult>> search(String query, {int maxResults = 5}) async {
    return [WebSearchResult(title: 'Result', url: 'https://example.test', snippet: 'snippet for $query')];
  }
}

void main() {
  test('AiClient completes a tool call round trip', () async {
    var calls = 0;
    final client = AiClient(
      baseUrl: 'https://example.test/v1',
      apiKey: '',
      httpClient: MockClient((request) async {
        calls++;
        if (calls == 1) {
          return http.Response(
            jsonEncode({
              'model': 'test',
              'choices': [
                {
                  'message': {
                    'content': '',
                    'tool_calls': [
                      {
                        'id': 'call1',
                        'type': 'function',
                        'function': {
                          'name': 'web_search',
                          'arguments': jsonEncode({'query': 'matric mock'}),
                        },
                      }
                    ],
                  },
                  'finish_reason': 'tool_calls',
                }
              ],
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response(
          jsonEncode({
            'model': 'test',
            'choices': [
              {
                'message': {'content': 'Final answer with search.'},
                'finish_reason': 'stop',
              }
            ],
            'usage': {'prompt_tokens': 10, 'completion_tokens': 5},
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    );

    final searches = <String>[];
    final result = await client.stream(
      model: 'test-model',
      messages: const [AiMessage('user', 'Search please.')],
      webSearch: true,
      webSearchClient: const FakeWebSearchClient(),
      onWebSearch: searches.add,
    );

    expect(result.text, 'Final answer with search.');
    expect(searches, contains('matric mock'));
    expect(calls, 2);
    client.close();
  });

  test('AiClient falls back when tools are unsupported', () async {
    final client = AiClient(
      baseUrl: 'https://example.test/v1',
      apiKey: '',
      httpClient: MockClient((request) async {
        final body = request.body;
        if (body.contains('"tools"')) {
          return http.Response('{"error":"tools not supported"}', 400,
              headers: {'content-type': 'application/json'});
        }
        return http.Response(
          jsonEncode({
            'model': 'test',
            'choices': [
              {
                'message': {'content': 'Fallback answer.'},
                'finish_reason': 'stop',
              }
            ],
          }),
          200,
           headers: {'content-type': 'application/json'},
         );
      }),
    );

    final result = await client.stream(
      model: 'test-model',
      messages: const [AiMessage('user', 'Search please.')],
      webSearch: true,
      webSearchClient: const FakeWebSearchClient(),
    );

    expect(result.text, 'Fallback answer.');
    client.close();
  });
}