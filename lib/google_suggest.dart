import 'dart:convert';
import 'package:http/http.dart' as http;

/// Google'ın açık autocomplete servisinden doğrudan öneri çeker.
/// Kredi harcamaz, anahtar gerektirmez.
///
/// Endpoint `["sorgu", ["öneri1","öneri2",...], ...]` biçiminde döner.
///
/// Not: Web (tarayıcı) hedefinde Google bu uca CORS izni vermez; bu yüzden
/// web'de sessizce boş döner (uygulama yine de çalışır). Mobil/masaüstünde
/// sorunsuz çalışır.
class GoogleSuggest {
  final http.Client _http;
  GoogleSuggest([http.Client? client]) : _http = client ?? http.Client();

  Future<List<String>> fetch(String query, {String hl = 'tr'}) async {
    final q = query.trim();
    if (q.isEmpty) return const [];

    final uri =
        Uri.parse('https://suggestqueries.google.com/complete/search').replace(
      queryParameters: {'client': 'firefox', 'hl': hl, 'q': q},
    );

    try {
      final res = await _http.get(uri).timeout(const Duration(seconds: 6));
      if (res.statusCode != 200) return const [];
      // Charset her zaman belirtilmediğinden gövdeyi UTF-8 olarak çöz
      // (Türkçe karakterler bozulmasın).
      final data = jsonDecode(utf8.decode(res.bodyBytes));
      if (data is List && data.length >= 2 && data[1] is List) {
        return (data[1] as List).map((e) => e.toString()).toList();
      }
    } catch (_) {/* öneriler kritik değil */}
    return const [];
  }

  void dispose() => _http.close();
}
