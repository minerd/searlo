import 'package:flutter/foundation.dart';

import 'models.dart';

/// Bir SERP sağlayıcısının (Searlo, ApiSerpent, …) ortak sözleşmesi.
/// UI yalnızca bu arayüze bağımlıdır; sağlayıcı ayarlardan değiştirilebilir.
abstract class SearchProvider {
  /// Kullanıcıya gösterilen ad.
  String get name;

  /// Bu sağlayıcının yapılandırılmış (anahtarlı) olup olmadığı.
  bool get isConfigured;

  /// Kalan kredi (destekleniyorsa); değilse null kalır.
  ValueNotifier<int?> get credits;

  /// Tek istekte istenebilecek azami sonuç sayısı (sayfa boyutu).
  int get maxPageSize;

  bool get supportsImages;
  bool get supportsNews;
  bool get supportsVideos;
  bool get supportsShopping;

  Future<SearchPage<OrganicResult>> web(
    String q, {
    int limit,
    int page,
    String? gl,
    String? hl,
    String safe,
  });

  Future<SearchPage<ImageResult>> images(
    String q, {
    int limit,
    int page,
    String? gl,
    String? hl,
  });

  Future<SearchPage<NewsResult>> news(
    String q, {
    int limit,
    int page,
    String? gl,
    String? hl,
  });

  Future<SearchPage<VideoResult>> videos(
    String q, {
    int limit,
    int page,
    String? gl,
    String? hl,
  });

  Future<SearchPage<ShoppingResult>> shopping(
    String q, {
    int limit,
    int page,
    String? gl,
    String? hl,
  });

  void dispose();
}
