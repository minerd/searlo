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

    // ie/oe=utf-8 ZORUNLU: aksi halde hl=tr için Google ISO-8859-9 döner,
    // utf8.decode patlar ve öneriler boş gelir.
    final uri =
        Uri.parse('https://suggestqueries.google.com/complete/search').replace(
      queryParameters: {
        'client': 'firefox',
        'hl': hl,
        'ie': 'utf-8',
        'oe': 'utf-8',
        'q': q,
      },
    );

    try {
      final res = await _http.get(uri, headers: {
        // Tarayıcı benzeri UA olmadan Google JSON yerine HTML dönebiliyor.
        'User-Agent':
            'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36',
      }).timeout(const Duration(seconds: 6));
      if (res.statusCode != 200) return const [];
      final data = jsonDecode(utf8.decode(res.bodyBytes));
      if (data is List && data.length >= 2 && data[1] is List) {
        return (data[1] as List).map((e) => e.toString()).toList();
      }
    } catch (_) {/* öneriler kritik değil */}
    return const [];
  }

  void dispose() => _http.close();
}
