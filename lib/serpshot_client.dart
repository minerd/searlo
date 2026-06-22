import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'config.dart';
import 'models.dart';
import 'search_provider.dart';
import 'searlo_client.dart' show SearloException;

/// serpshot.com SERP sağlayıcısı.
///
/// POST https://api.serpshot.com/api/search/google
/// Kimlik: `X-API-Key: <key>` · Gövde: JSON `{queries, num, gl, hl, page, type}`
///
/// `type` yalnızca `search` (web) veya `image` (görseller) kabul eder.
/// Sayfalama `page` ile gerçek çalışır. Web başlık/snippet'leri HTML etiketli
/// gelir; temizlenir.
class SerpShotClient implements SearchProvider {
  final http.Client _http;
  SerpShotClient([http.Client? client]) : _http = client ?? http.Client();

  @override
  String get name => 'SerpShot';

  @override
  bool get isConfigured => SerpShotConfig.hasKey;

  @override
  int get maxPageSize => 100;

  @override
  bool get supportsImages => true;
  @override
  bool get supportsNews => false;
  @override
  bool get supportsVideos => false;
  @override
  bool get supportsShopping => false;

  // SerpShot kalan kredi başlığı yayınlamıyor; gösterge boş kalır.
  @override
  final ValueNotifier<int?> credits = ValueNotifier<int?>(null);

  Future<Map<String, dynamic>> _post(Map<String, dynamic> bodyMap) async {
    if (!isConfigured) {
      throw SearloException(401,
          'SerpShot anahtarı tanımlı değil. --dart-define=SERPSHOT_API_KEY=... ile başlatın.');
    }

    final uri = Uri.parse('${SerpShotConfig.baseUrl}/search/google');
    late http.Response res;
    try {
      res = await _http
          .post(uri,
              headers: {
                'X-API-Key': SerpShotConfig.apiKey,
                'Content-Type': 'application/json',
                'Accept': 'application/json',
              },
              body: jsonEncode(bodyMap))
          .timeout(const Duration(seconds: 25));
    } catch (e) {
      throw SearloException(0, 'Ağ hatası: $e', retryable: true);
    }

    Map<String, dynamic> body;
    try {
      body = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
    } catch (_) {
      throw SearloException(res.statusCode, 'Yanıt çözümlenemedi.');
    }

    final code = (body['code'] is int) ? body['code'] as int : res.statusCode;
    if (code != 200) {
      throw SearloException(code, (body['msg'] ?? 'Bilinmeyen hata').toString(),
          retryable: code == 503 || code == 429);
    }
    return body;
  }

  /// data[0]'ı döndürür (tek sorgu gönderiyoruz).
  Map<String, dynamic>? _first(Map<String, dynamic> body) {
    final data = body['data'];
    if (data is List && data.isNotEmpty && data.first is Map) {
      return (data.first as Map).cast<String, dynamic>();
    }
    return null;
  }

  SearchMeta _meta(Map<String, dynamic>? first, int page, int count, int requested) {
    final info = first?['search_info'];
    int total = count;
    if (info is Map) {
      total = int.tryParse('${info['total_results']}') ?? count;
    }
    // Sayfa dolduysa devamı var varsay (page gerçek çalışıyor).
    final hasNext = count >= requested && count > 0;
    return SearchMeta(
      page: page,
      nextPage: hasNext ? page + 1 : null,
      previousPage: page > 1 ? page - 1 : null,
      totalResults: total,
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
    final body = await _post({
      'queries': [q],
      'type': 'search',
      'num': limit.clamp(1, 100),
      'page': page,
      'gl': ?gl,
      'hl': ?hl,
    });
    final first = _first(body);
    final raw = _results(first);
    return SearchPage(
      meta: _meta(first, page, raw.length, limit),
      items: raw.asMap().entries.map((e) {
        final j = e.value;
        final link = _str(j['link'] ?? j['url']);
        final domain = _domain(link);
        return OrganicResult(
          position: _int(j['position']) ?? (e.key + 1 + (page - 1) * limit),
          title: _clean(_str(j['title'])),
          link: link,
          snippet: _clean(_str(j['snippet'] ?? j['description'])),
          domain: domain,
          displayedLink: domain,
          favicon: domain.isEmpty
              ? null
              : 'https://www.google.com/s2/favicons?domain=$domain&sz=32',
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
    final body = await _post({
      'queries': [q],
      'type': 'image',
      'num': limit.clamp(1, 100),
      'page': page,
      'gl': ?gl,
      'hl': ?hl,
    });
    final first = _first(body);
    final raw = _results(first);
    return SearchPage(
      meta: _meta(first, page, raw.length, limit),
      items: raw.asMap().entries.map((e) {
        final j = e.value;
        return ImageResult(
          position: _int(j['position']) ?? (e.key + 1),
          title: _clean(_str(j['title'])),
          imageUrl: _str(j['imageUrl'] ?? j['thumbnailUrl']),
          source: (j['source'] ?? j['domain'])?.toString(),
          sourceUrl: (j['link'] ?? j['imageUrl'])?.toString(),
        );
      }).toList(),
    );
  }

  Never _unsupported() => throw SearloException(400,
      'SerpShot yalnızca Web ve Görseller aramasını destekler. Haberler/Video için Searlo sağlayıcısına geçin.');

  @override
  Future<SearchPage<NewsResult>> news(String q,
          {int limit = 10, int page = 1, String? gl, String? hl}) async =>
      _unsupported();

  @override
  Future<SearchPage<VideoResult>> videos(String q,
          {int limit = 10, int page = 1, String? gl, String? hl}) async =>
      _unsupported();

  @override
  Future<SearchPage<ShoppingResult>> shopping(String q,
          {int limit = 20, int page = 1, String? gl, String? hl}) async =>
      _unsupported();

  @override
  void dispose() => _http.close();

  // ---- yardımcılar ----

  static List<Map<String, dynamic>> _results(Map<String, dynamic>? first) {
    final r = first?['results'];
    if (r is List) return r.whereType<Map<String, dynamic>>().toList();
    return const [];
  }

  /// HTML etiketlerini ve yaygın entity'leri temizler.
  static String _clean(String s) {
    var t = s.replaceAll(RegExp(r'<[^>]*>'), '');
    const entities = {
      '&middot;': '·', '&nbsp;': ' ', '&amp;': '&', '&quot;': '"',
      '&#39;': "'", '&apos;': "'", '&lt;': '<', '&gt;': '>',
      '&hellip;': '…', '&mdash;': '—', '&ndash;': '–',
    };
    entities.forEach((k, v) => t = t.replaceAll(k, v));
    return t.trim();
  }

  static String _domain(String url) {
    final host = Uri.tryParse(url)?.host ?? '';
    return host.startsWith('www.') ? host.substring(4) : host;
  }

  static String _str(dynamic v) => v?.toString() ?? '';
  static int? _int(dynamic v) {
    if (v == null) return null;
    if (v is int) return v;
    if (v is double) return v.toInt();
    return int.tryParse(v.toString());
  }
}
