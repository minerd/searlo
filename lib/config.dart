/// Searlo API yapılandırması.
///
/// API anahtarı kaynak koda GÖMÜLMEZ; derleme/çalıştırma sırasında ortam
/// değişkeni olarak verilir:
///
///   flutter run    --dart-define=SEARLO_API_KEY=sk_...
///   flutter build  --dart-define=SEARLO_API_KEY=sk_...
///
/// Böylece anahtar public repoda yer almaz. Anahtar verilmezse uygulama
/// çalışır ama her istek 401 döner ve kullanıcıya uyarı gösterilir.
class SearloConfig {
  static const String baseUrl = 'https://api.searlo.tech/api/v1';

  static const String apiKey =
      String.fromEnvironment('SEARLO_API_KEY', defaultValue: '');

  static bool get hasKey => apiKey.isNotEmpty;
}

/// SerpShot (serpshot.com) üçüncü sağlayıcı yapılandırması.
///
///   flutter run --dart-define=SERPSHOT_API_KEY=...
class SerpShotConfig {
  static const String baseUrl = 'https://api.serpshot.com/api';

  static const String apiKey =
      String.fromEnvironment('SERPSHOT_API_KEY', defaultValue: '');

  static bool get hasKey => apiKey.isNotEmpty;
}

/// ApiSerpent (apiserpent.com) ikinci sağlayıcı yapılandırması.
///
///   flutter run --dart-define=APISERPENT_API_KEY=sk_live_...
class ApiSerpentConfig {
  static const String baseUrl = 'https://apiserpent.com/api';

  static const String apiKey =
      String.fromEnvironment('APISERPENT_API_KEY', defaultValue: '');

  static bool get hasKey => apiKey.isNotEmpty;
}
