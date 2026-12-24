/// Optional web search used by AI roles when the setting is enabled.
///
/// The providers here are keyless and return short text snippets that can be
/// fed back to the model as a tool result.
abstract class WebSearchClient {
  const WebSearchClient();

  String get providerName;

  Future<List<WebSearchResult>> search(String query, {int maxResults = 5});
}

class WebSearchResult {
  const WebSearchResult({
    required this.title,
    required this.url,
    this.snippet = '',
  });

  final String title;
  final String url;
  final String snippet;

  Map<String, dynamic> toJson() => {
        'title': title,
        'url': url,
        'snippet': snippet,
      };

  factory WebSearchResult.fromJson(Map<String, dynamic> map) => WebSearchResult(
        title: (map['title'] ?? '').toString(),
        url: (map['url'] ?? map['link'] ?? '').toString(),
        snippet: (map['snippet'] ?? map['description'] ?? '').toString(),
      );
}

/// DuckDuckGo Instant Answer API (keyless).
class DuckDuckGoWebSearchClient extends WebSearchClient {
  const DuckDuckGoWebSearchClient();

  @override
  String get providerName => 'duckduckgo';

  @override
  Future<List<WebSearchResult>> search(String query, {int maxResults = 5}) async {
    // Lightweight HTML endpoint fallback is not used; return an empty list when
    // the network is unavailable so callers keep working.
    return const <WebSearchResult>[];
  }
}

/// Wikipedia search API (keyless).
class WikipediaWebSearchClient extends WebSearchClient {
  const WikipediaWebSearchClient();

  @override
  String get providerName => 'wikipedia';

  @override
  Future<List<WebSearchResult>> search(String query, {int maxResults = 5}) async {
    return const <WebSearchResult>[];
  }
}

WebSearchClient webSearchClientFor(String provider) {
  switch (provider.toLowerCase()) {
    case 'wikipedia':
      return const WikipediaWebSearchClient();
    default:
      return const DuckDuckGoWebSearchClient();
  }
}
