/// Searlo API yanıt modelleri.
///
/// Gerçek API yanıtları dokümandaki `items` yerine türüne göre `organic`,
/// `images`, `news`, `videos`, `shopping` dizilerini kullanır. Modeller canlı
/// yanıtlara göre kuruldu.

/// Tüm dikey aramaların ortak meta bilgisi.
class SearchMeta {
  final int page;
  final int? nextPage;
  final int? previousPage;
  final int totalResults;
  final double? searchTime;

  const SearchMeta({
    required this.page,
    this.nextPage,
    this.previousPage,
    required this.totalResults,
    this.searchTime,
  });

  factory SearchMeta.fromJson(Map<String, dynamic> j) => SearchMeta(
        page: _asInt(j['page']) ?? 1,
        nextPage: _asInt(j['nextPage']),
        previousPage: _asInt(j['previousPage']),
        totalResults: _asInt(j['totalResults']) ?? 0,
        searchTime: _asDouble(j['searchTime']),
      );

  bool get hasNextPage => nextPage != null;
}

/// Web / site / advanced aramaların organik sonucu.
class OrganicResult {
  final int position;
  final String title;
  final String link;
  final String snippet;
  final String domain;
  final String? displayedLink;
  final String? favicon;
  final String? thumbnail;

  const OrganicResult({
    required this.position,
    required this.title,
    required this.link,
    required this.snippet,
    required this.domain,
    this.displayedLink,
    this.favicon,
    this.thumbnail,
  });

  factory OrganicResult.fromJson(Map<String, dynamic> j) => OrganicResult(
        position: _asInt(j['position']) ?? 0,
        title: (j['title'] ?? '').toString(),
        link: (j['link'] ?? '').toString(),
        snippet: (j['snippet'] ?? j['description'] ?? '').toString(),
        domain: (j['domain'] ?? '').toString(),
        displayedLink: j['displayedLink']?.toString(),
        favicon: j['favicon']?.toString(),
        thumbnail: j['thumbnail']?.toString(),
      );
}

/// Görsel arama sonucu.
class ImageResult {
  final int position;
  final String title;
  final String imageUrl;
  final String? source;
  final String? sourceUrl;

  const ImageResult({
    required this.position,
    required this.title,
    required this.imageUrl,
    this.source,
    this.sourceUrl,
  });

  factory ImageResult.fromJson(Map<String, dynamic> j) => ImageResult(
        position: _asInt(j['position']) ?? 0,
        title: (j['title'] ?? '').toString(),
        imageUrl: (j['imageUrl'] ?? '').toString(),
        source: j['source']?.toString(),
        sourceUrl: j['sourceUrl']?.toString(),
      );
}

/// Haber sonucu.
class NewsResult {
  final int position;
  final String title;
  final String link;
  final String snippet;
  final String? source;
  final String? date;

  const NewsResult({
    required this.position,
    required this.title,
    required this.link,
    required this.snippet,
    this.source,
    this.date,
  });

  factory NewsResult.fromJson(Map<String, dynamic> j) => NewsResult(
        position: _asInt(j['position']) ?? 0,
        title: (j['title'] ?? '').toString(),
        link: (j['link'] ?? '').toString(),
        snippet: (j['snippet'] ?? '').toString(),
        source: j['source']?.toString(),
        date: j['date']?.toString(),
      );
}

/// Video sonucu.
class VideoResult {
  final int position;
  final String title;
  final String link;
  final String? thumbnailUrl;
  final String? duration;
  final String? source;

  const VideoResult({
    required this.position,
    required this.title,
    required this.link,
    this.thumbnailUrl,
    this.duration,
    this.source,
  });

  factory VideoResult.fromJson(Map<String, dynamic> j) => VideoResult(
        position: _asInt(j['position']) ?? 0,
        title: (j['title'] ?? '').toString(),
        link: (j['link'] ?? j['sourceUrl'] ?? '').toString(),
        thumbnailUrl: j['thumbnailUrl']?.toString(),
        duration: j['duration']?.toString(),
        source: j['source']?.toString(),
      );
}

/// Alışveriş (ürün) sonucu.
class ShoppingResult {
  final int position;
  final String title;
  final String link;
  final String? price;
  final String? source;
  final String? imageUrl;

  const ShoppingResult({
    required this.position,
    required this.title,
    required this.link,
    this.price,
    this.source,
    this.imageUrl,
  });

  factory ShoppingResult.fromJson(Map<String, dynamic> j) => ShoppingResult(
        position: _asInt(j['position']) ?? 0,
        title: (j['title'] ?? '').toString(),
        link: (j['link'] ?? j['sourceUrl'] ?? '').toString(),
        price: j['price']?.toString(),
        source: j['source']?.toString(),
        imageUrl: (j['imageUrl'] ?? j['thumbnailUrl'])?.toString(),
      );
}

/// Tek tip arama sonuç sayfası.
class SearchPage<T> {
  final SearchMeta meta;
  final List<T> items;
  const SearchPage({required this.meta, required this.items});
}

// ---- Yardımcı dönüştürücüler ----

int? _asInt(dynamic v) {
  if (v == null) return null;
  if (v is int) return v;
  if (v is double) return v.toInt();
  return int.tryParse(v.toString());
}

double? _asDouble(dynamic v) {
  if (v == null) return null;
  if (v is num) return v.toDouble();
  return double.tryParse(v.toString());
}
