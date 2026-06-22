import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'config.dart';
import 'models.dart';
import 'search_provider.dart';
import 'searlo_client.dart' show SearloException;

/// apiserpent.com SERP sağlayıcısı.
///
/// GET https://apiserpent.com/api/search?q=&engine=google&num=&country=&language=
/// Kimlik: `X-API-Key: sk_live_...`
///
/// Not: Yanıt şeması canlı bir anahtarla doğrulanamadı; alan adları savunmacı
/// biçimde (link/url, snippet/description, position/rank …) eşlenir. Geçerli
/// anahtar geldiğinde örnek yanıta göre ince ayar yapılabilir.
class ApiSerpentClient implements SearchProvider {
  final http.Client _http;
  ApiSerpentClient([http.Client? client]) : _http = client ?? http.Client();

  @override
  String get name => 'ApiSerpent';

  @override
  bool get isConfigured => ApiSerpentConfig.hasKey;

  @override
  int get maxPageSize => 100;

  @override
  bool get supportsImages => true;
  @override
  bool get supportsNews => true;
  @override
  bool get supportsVideos => true;
  @override
  bool get supportsShopping => false;

  // ApiSerpent kredi başlığı yayınlamıyor; gösterge boş kalır.
  @override
  final ValueNotifier<int?> credits = ValueNotifier<int?>(null);

  // gl (Searlo/Google) -> ApiSerpent country kodu. gb -> uk farkı önemli.
  static const _countryMap = {'gb': 'uk'};

  Future<Map<String, dynamic>> _get(Map<String, dynamic> params) async {
    if (!isConfigured) {
      throw SearloException(401,
          'ApiSerpent anahtarı tanımlı değil. --dart-define=APISERPENT_API_KEY=sk_live_... ile başlatın.');
    }

    final query = <String, String>{};
    params.forEach((k, v) {
      if (v != null && v.toString().isNotEmpty) query[k] = v.toString();
    });

    final uri = Uri.parse('${ApiSerpentConfig.baseUrl}/search')
        .replace(queryParameters: query);

    late http.Response res;
    try {
      res = await _http.get(uri, headers: {
        'X-API-Key': ApiSerpentConfig.apiKey,
        'Accept': 'application/json',
      }).timeout(const Duration(seconds: 20));
    } catch (e) {
      throw SearloException(0, 'Ağ hatası: $e', retryable: true);
    }

    Map<String, dynamic> body;
    try {
      body = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
    } catch (_) {
      throw SearloException(res.statusCode, 'Yanıt çözümlenemedi.');
    }

    final ok = res.statusCode >= 200 && res.statusCode < 300;
    if (!ok || body['success'] == false || body['error'] != null) {
      final msg =
          (body['message'] ?? body['error'] ?? 'Bilinmeyen hata').toString();
      throw SearloException(res.statusCode, msg,
          retryable: res.statusCode == 503);
    }
    return body;
  }

  String? _country(String? gl) =>
      gl == null ? null : (_countryMap[gl] ?? gl);

  /// results / data altındaki dizilere esnek erişim.
  List<Map<String, dynamic>> _items(Map<String, dynamic> body, List<String> keys) {
    final containers = <dynamic>[
      body['results'],
      body['data'],
      body,
    ];
    for (final c in containers) {
      if (c is Map) {
        for (final k in keys) {
          final v = c[k];
          if (v is List) return v.whereType<Map<String, dynamic>>().toList();
        }
      }
    }
    return const [];
  }

  SearchMeta _meta(Map<String, dynamic> body, int page, int count, int pageSize) {
    final m = body['meta'];
    int total = count;
    bool? hasNext;
    if (m is Map) {
      total = _int(m['total'] ?? m['totalResults'] ?? m['total_results']) ?? count;
      if (m['hasNextPage'] != null) hasNext = m['hasNextPage'] == true;
      if (m['has_next'] != null) hasNext = m['has_next'] == true;
    }
    // Bilgi yoksa: sayfa dolduysa devamı olduğunu varsay.
    final next = hasNext ?? (count >= pageSize);
    return SearchMeta(
      page: page,
      nextPage: next ? page + 1 : null,
      previousPage: page > 1 ? page - 1 : null,
      totalResults: total,
      searchTime: null,
    );
  }

  @override
  Future<SearchPage<OrganicResult>> web(
    String q, {
    int limit = 10,
    int page = 1,
    String? gl,
    String? hl,
    String safe = 'off',
  }) async {
    final body = await _get({
      'q': q,
      'engine': 'google',
      'num': limit,
      'page': page,
      'country': _country(gl),
      'language': hl,
    });
    final raw = _items(body, ['organic', 'organic_results', 'results']);
    return SearchPage(
      meta: _meta(body, page, raw.length, limit),
      items: raw.asMap().entries.map((e) {
        final j = e.value;
        return OrganicResult(
          position: _int(j['position'] ?? j['rank']) ?? (e.key + 1 + (page - 1) * limit),
          title: _str(j['title']),
          link: _str(j['link'] ?? j['url']),
          snippet: _str(j['snippet'] ?? j['description'] ?? j['desc']),
          domain: _str(j['domain'] ?? j['source'] ?? j['displayed_link']),
          displayedLink: (j['displayed_link'] ?? j['displayedLink'])?.toString(),
          favicon: j['favicon']?.toString(),
          thumbnail: (j['thumbnail'] ?? j['image'])?.toString(),
        );
      }).toList(),
    );
  }

  @override
  Future<SearchPage<ImageResult>> images(
    String q, {
    int limit = 20,
    int page = 1,
    String? gl,
    String? hl,
  }) async {
    final body = await _get({
      'q': q,
      'engine': 'google',
      'type': 'images',
      'num': limit,
      'page': page,
      'country': _country(gl),
      'language': hl,
    });
    final raw = _items(body, ['images', 'image_results']);
    return SearchPage(
      meta: _meta(body, page, raw.length, limit),
      items: raw.asMap().entries.map((e) {
        final j = e.value;
        return ImageResult(
          position: _int(j['position']) ?? (e.key + 1),
          title: _str(j['title'] ?? j['alt']),
          imageUrl: _str(j['imageUrl'] ?? j['image'] ?? j['url'] ?? j['original']),
          source: (j['source'] ?? j['domain'])?.toString(),
          sourceUrl: (j['sourceUrl'] ?? j['link'] ?? j['source_url'])?.toString(),
        );
      }).toList(),
    );
  }

  @override
  Future<SearchPage<NewsResult>> news(
    String q, {
    int limit = 10,
    int page = 1,
    String? gl,
    String? hl,
  }) async {
    final body = await _get({
      'q': q,
      'engine': 'google',
      'type': 'news',
      'num': limit,
      'page': page,
      'country': _country(gl),
      'language': hl,
    });
    final raw = _items(body, ['news', 'news_results']);
    return SearchPage(
      meta: _meta(body, page, raw.length, limit),
      items: raw.asMap().entries.map((e) {
        final j = e.value;
        return NewsResult(
          position: _int(j['position']) ?? (e.key + 1),
          title: _str(j['title']),
          link: _str(j['link'] ?? j['url']),
          snippet: _str(j['snippet'] ?? j['description']),
          source: (j['source'] ?? j['domain'])?.toString(),
          date: (j['date'] ?? j['published'] ?? j['publishedDate'])?.toString(),
        );
      }).toList(),
    );
  }

  @override
  Future<SearchPage<VideoResult>> videos(
    String q, {
    int limit = 10,
    int page = 1,
    String? gl,
    String? hl,
  }) async {
    final body = await _get({
      'q': q,
      'engine': 'google',
      'type': 'videos',
      'num': limit,
      'page': page,
      'country': _country(gl),
      'language': hl,
    });
    final raw = _items(body, ['videos', 'video_results']);
    return SearchPage(
      meta: _meta(body, page, raw.length, limit),
      items: raw.asMap().entries.map((e) {
        final j = e.value;
        return VideoResult(
          position: _int(j['position']) ?? (e.key + 1),
          title: _str(j['title']),
          link: _str(j['link'] ?? j['url']),
          thumbnailUrl: (j['thumbnailUrl'] ?? j['thumbnail'] ?? j['image'])?.toString(),
          duration: j['duration']?.toString(),
          source: (j['source'] ?? j['channel'] ?? j['domain'])?.toString(),
        );
      }).toList(),
    );
  }

  @override
  Future<SearchPage<ShoppingResult>> shopping(
    String q, {
    int limit = 20,
    int page = 1,
    String? gl,
    String? hl,
  }) async {
    throw SearloException(
        400, 'ApiSerpent bu uygulamada alışveriş aramasını desteklemiyor.');
  }

  @override
  void dispose() => _http.close();

  static String _str(dynamic v) => v?.toString() ?? '';
  static int? _int(dynamic v) {
    if (v == null) return null;
    if (v is int) return v;
    if (v is double) return v.toInt();
    return int.tryParse(v.toString());
  }
}
