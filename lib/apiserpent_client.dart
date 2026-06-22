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

  // Bu uçta `type` paramı yok sayılıyor; her zaman web organik dönüyor.
  // Bu yüzden ApiSerpent yalnızca Web aramasını destekler.
  @override
  bool get supportsImages => false;
  @override
  bool get supportsNews => false;
  @override
  bool get supportsVideos => false;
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

  // ApiSerpent `page` paramını yok sayıyor (page=2 aynı sonuçları döner).
  // Bu yüzden tek istekte `num` kadar sonuç çekip sayfalamayı kapatıyoruz;
  // aksi halde "daha fazla yükle" aynı sonuçları tekrar eklerdi.
  SearchMeta _meta(Map<String, dynamic> body, int count) {
    return SearchMeta(
      page: 1,
      nextPage: null,
      previousPage: null,
      totalResults: count,
      searchTime: null,
    );
  }

  /// displayedUrl ("a.b.com/x") veya tam URL'den alan adını çıkarır.
  static String _domain(String displayed, String url) {
    var host = displayed.split('/').first.trim();
    if (host.isEmpty) host = Uri.tryParse(url)?.host ?? '';
    return host.startsWith('www.') ? host.substring(4) : host;
  }

  @override
  Future<SearchPage<OrganicResult>> web(
    String q, {
    int limit = 20, // tek istek; sayfalama yok, bu yüzden cömert
    int page = 1,
    String? gl,
    String? hl,
    String safe = 'off',
  }) async {
    final body = await _get({
      'q': q,
      'engine': 'google',
      'num': limit.clamp(1, 100),
      'country': _country(gl),
      'language': hl,
    });
    final raw = _items(body, ['organic', 'organic_results', 'results']);
    return SearchPage(
      meta: _meta(body, raw.length),
      items: raw.asMap().entries.map((e) {
        final j = e.value;
        final url = _str(j['url'] ?? j['link']);
        final displayed = _str(j['displayedUrl'] ?? j['displayed_link']);
        final domain = _domain(displayed, url);
        return OrganicResult(
          position: _int(j['position'] ?? j['rank']) ?? (e.key + 1),
          title: _str(j['title']),
          link: url,
          snippet: _str(j['snippet'] ?? j['description'] ?? j['desc']),
          domain: domain,
          displayedLink: displayed.isEmpty ? domain : displayed,
          favicon: domain.isEmpty
              ? null
              : 'https://www.google.com/s2/favicons?domain=$domain&sz=32',
          thumbnail: null,
        );
      }).toList(),
    );
  }

  Never _unsupported() => throw SearloException(400,
      'ApiSerpent yalnızca Web aramasını destekler. Görseller/Haberler/Video için Searlo sağlayıcısına geçin.');

  @override
  Future<SearchPage<ImageResult>> images(String q,
          {int limit = 20, int page = 1, String? gl, String? hl}) async =>
      _unsupported();

  @override
  Future<SearchPage<NewsResult>> news(String q,
          {int limit = 10, int page = 1, String? gl, String? hl}) async =>
      _unsupported();

  @override
  Future<SearchPage<VideoResult>> videos(String q,
          {int limit = 10, int page = 1, String? gl, String? hl}) async =>
      _unsupported();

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
