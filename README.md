# Searlo — Flutter Arama İstemcisi

[Searlo SERP API](https://searlo.tech) üzerine kurulu, çok platformlu (Android / iOS / Web / Windows) arama uygulaması. Tek arama kutusundan Web, Görsel, Haber, Video ve Alışveriş sonuçlarına sekmeli erişim.

## Özellikler

- 🔎 **5 sekme:** Web · Görseller (grid) · Haberler · Video · Alışveriş
- ⌨️ **Otomatik tamamlama** (`/search/suggestions`, 300 ms debounce)
- ♾️ **Sonsuz kaydırma** + "daha fazla yükle" (sayfalama)
- 🌍 **Ülke / dil seçici** (`gl` / `hl`) ve güvenli arama anahtarı
- 🕘 **Arama geçmişi** ve ❤️ **favoriler** (cihazda `shared_preferences`)
- 🔗 Sonuçları harici tarayıcıda açma (`url_launcher`)
- 💳 Kalan kredi göstergesi (`X-Credits-Remaining` başlığı)

## Mimari

| Dosya | Sorumluluk |
|---|---|
| `lib/config.dart` | Base URL + API anahtarı |
| `lib/models.dart` | Yanıt modelleri (organic/images/news/videos/shopping) |
| `lib/searlo_client.dart` | HTTP istemci, hata yönetimi, kredi takibi |
| `lib/result_views.dart` | Sekme gövdesi: yükleme/hata/boş + sayfalama |
| `lib/tiles.dart` | Sonuç kartları + favori düğmesi |
| `lib/storage.dart` | Geçmiş & favori kalıcılığı |
| `lib/favorites_page.dart` | Favoriler ekranı |
| `lib/main.dart` | Uygulama + arama ekranı + sekmeler |

## Çalıştırma

API anahtarı koda gömülü değildir; `--dart-define` ile verilir:

```bash
flutter pub get

# Masaüstü
flutter run -d windows --dart-define=SEARLO_API_KEY=sk_xxx
# Bağlı cihaz / emülatör
flutter run            --dart-define=SEARLO_API_KEY=sk_xxx
# Web
flutter run -d chrome  --dart-define=SEARLO_API_KEY=sk_xxx
```

[dashboard.searlo.tech](https://dashboard.searlo.tech) → API Keys'ten ücretsiz anahtar (3.000 kredi) alabilirsin.

## ⚠️ Güvenlik

- API anahtarı `--dart-define` ile dışarıdan verilir, **repoya işlenmez**.
- Anahtar yine de derlenmiş istemci ikilisi (APK/web JS) içine gömülür; geniş dağıtımda **anahtarı bir proxy (ör. Cloudflare Worker) arkasına alın**.

> Not: `trending` ve zaman zaman `shopping` endpoint'leri sunucu tarafında geçici olarak devre dışı olabilir; uygulama bu durumda zarif hata gösterir.
