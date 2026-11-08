import 'dart:convert';
import 'package:http/http.dart' as http;

class YoutubeOembedService {
  final http.Client _httpClient;

  YoutubeOembedService({http.Client? httpClient}) : _httpClient = httpClient ?? http.Client();

  Future<String?> fetchVideoTitle(String url) async {
    final cleanUrl = url.trim();
    if (cleanUrl.isEmpty) return null;

    final oembedUri = Uri.parse(
      'https://www.youtube.com/oembed?url=${Uri.encodeComponent(cleanUrl)}&format=json',
    );

    try {
      final response = await _httpClient.get(oembedUri).timeout(const Duration(seconds: 6));
      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic> && decoded.containsKey('title')) {
          final title = decoded['title'] as String?;
          return title?.trim();
        }
      }
      return null;
    } catch (_) {
      return null;
    }
  }
}
