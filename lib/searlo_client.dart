import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'config.dart';
import 'models.dart';
import 'search_provider.dart';

/// API'den dönen iş/kota hatalarını taşıyan istisna.
class SearloException implements Exception {
  final int statusCode;
  final String message;
  final bool retryable;
  SearloException(this.statusCode, this.message, {this.retryable = false});

  @override
  String toString() => message;

  /// Kullanıcıya gösterilecek, Türkçeleştirilmiş kısa açıklama.
  String get userMessage {
    switch (statusCode) {
      case 401:
        return 'API anahtarı geçersiz veya eksik.';
      case 402:
        return 'Kredi yetersiz. Panodan kredi ekleyin.';
      case 429:
        return 'Çok fazla istek. Biraz bekleyip tekrar deneyin.';
      case 503:
        return 'Servis geçici olarak meşgul. Tekrar deneyin.';
      default:
        return message;
    }
  }
}

/// Searlo arama API'sini saran istemci.
///
/// Her başarılı yanıttan sonra [remainingCredits] güncellenir
/// (X-Credits-Remaining başlığından).
class SearloClient implements SearchProvider {
  final http.Client _http;
  SearloClient([http.Client? client]) : _http = client ?? http.Client();

  @override
  String get name => 'Searlo';

  @override
  bool get isConfigured => SearloConfig.hasKey;

  @override
  int get maxPageSize => 10;

  @override
  bool get supportsImages => true;
  @override
  bool get supportsNews => true;
  @override
  bool get supportsVideos => true;
  @override
  bool get supportsShopping => true;

  /// Son yanıttaki kalan kredi (X-Credits-Remaining). UI dinleyebilir.
  @override
  final ValueNotifier<int?> credits = ValueNotifier<int?>(null);

  Future<Map<String, dynamic>> _get(
    String path,
    Map<String, dynamic> params,
  ) async {
    final query = <String, String>{};
    params.forEach((k, v) {
      if (v != null && v.toString().isNotEmpty) query[k] = v.toString();
    });

    if (!SearloConfig.hasKey) {
      throw SearloException(401,
          'API anahtarı tanımlı değil. Uygulamayı --dart-define=SEARLO_API_KEY=sk_... ile başlatın.');
    }

    final uri = Uri.parse('${SearloConfig.baseUrl}$path')
        .replace(queryParameters: query);

    late http.Response res;
    try {
      res = await _http.get(uri, headers: {
        'x-api-key': SearloConfig.apiKey,
        'Accept': 'application/json',
      }).timeout(const Duration(seconds: 20));
    } catch (e) {
      throw SearloException(0, 'Ağ hatası: $e', retryable: true);
    }

    final creditsHeader = res.headers['x-credits-remaining'];
    if (creditsHeader != null) credits.value = int.tryParse(creditsHeader);

    Map<String, dynamic> body;
    try {
      body = jsonDecode(res.body) as Map<String, dynamic>;
    } catch (_) {
      throw SearloException(res.statusCode, 'Yanıt çözümlenemedi.');
    }

    // Servis 200 dönse bile success:false olabilir (ör. shopping).
    final ok = res.statusCode >= 200 && res.statusCode < 300;
    final softFail = body['success'] == false;
    if (!ok || softFail) {
      final msg = (body['message'] ?? body['error'] ?? 'Bilinmeyen hata')
          .toString();
      final retryable = body['retryable'] == true || res.statusCode == 503;
      throw SearloException(res.statusCode, msg, retryable: retryable);
    }
    return body;
  }

  // ---- Dikey aramalar ----

  @override
  Future<SearchPage<OrganicResult>> web(
    String q, {
    int limit = 10,
    int page = 1,
    String? gl,
    String? hl,
    String safe = 'off',
  }) async {
    final j = await _get('/search/web', {
      'q': q,
      'limit': limit,
      'page': page,
      'gl': gl,
      'hl': hl,
      'safe': safe,
    });
    return SearchPage(
      meta: SearchMeta.fromJson(j),
      items: _list(j['organic']).map(OrganicResult.fromJson).toList(),
    );
  }

  @override
  Future<SearchPage<ImageResult>> images(
    String q, {
    int limit = 10,
    int page = 1,
    String? gl,
    String? hl,
  }) async {
    final j = await _get('/search/images', {
      'q': q,
      'limit': limit,
      'page': page,
      'gl': gl,
      'hl': hl,
    });
    return SearchPage(
      meta: SearchMeta.fromJson(j),
      items: _list(j['images']).map(ImageResult.fromJson).toList(),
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
    final j = await _get('/search/news', {
      'q': q,
      'limit': limit,
      'page': page,
      'gl': gl,
      'hl': hl,
    });
    return SearchPage(
      meta: SearchMeta.fromJson(j),
      items: _list(j['news']).map(NewsResult.fromJson).toList(),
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
    final j = await _get('/search/videos', {
      'q': q,
      'limit': limit,
      'page': page,
      'gl': gl,
      'hl': hl,
    });
    return SearchPage(
      meta: SearchMeta.fromJson(j),
      items: _list(j['videos']).map(VideoResult.fromJson).toList(),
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
    final j = await _get('/search/shopping', {
      'q': q,
      'limit': limit,
      'page': page,
      'gl': gl,
      'hl': hl,
    });
    return SearchPage(
      meta: SearchMeta.fromJson(j),
      items: _list(j['shopping'] ?? j['products'])
          .map(ShoppingResult.fromJson)
          .toList(),
    );
  }

  /// Otomatik tamamlama önerileri (0.5 kredi).
  Future<List<String>> suggestions(String q, {String? gl, String? hl}) async {
    if (q.trim().isEmpty) return const [];
    final j = await _get('/search/suggestions', {'q': q, 'gl': gl, 'hl': hl});
    final data = j['data'];
    if (data is Map && data['suggestions'] is List) {
      return (data['suggestions'] as List).map((e) => e.toString()).toList();
    }
    return const [];
  }

  static List<Map<String, dynamic>> _list(dynamic v) {
    if (v is List) {
      return v.whereType<Map<String, dynamic>>().toList();
    }
    return const [];
  }

  @override
  void dispose() => _http.close();
}
