import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

/// Arama geçmişi ve favori sonuçları cihazda saklar (shared_preferences).
class LocalStore {
  static const _kHistory = 'search_history';
  static const _kFavorites = 'favorites';
  static const _maxHistory = 50;

  final SharedPreferences _prefs;
  LocalStore(this._prefs);

  static Future<LocalStore> open() async =>
      LocalStore(await SharedPreferences.getInstance());

  // ---- Geçmiş ----

  List<String> get history => _prefs.getStringList(_kHistory) ?? const [];

  Future<void> addhistory(String query) async {
    final q = query.trim();
    if (q.isEmpty) return;
    final list = history.toList()..removeWhere((e) => e.toLowerCase() == q.toLowerCase());
    list.insert(0, q);
    if (list.length > _maxHistory) list.removeRange(_maxHistory, list.length);
    await _prefs.setStringList(_kHistory, list);
  }

  Future<void> clearHistory() async => _prefs.remove(_kHistory);

  // ---- Favoriler ----
  // Her favori {title, link, snippet} olarak JSON saklanır.

  List<Map<String, String>> get favorites {
    final raw = _prefs.getStringList(_kFavorites) ?? const [];
    return raw.map((s) {
      final m = jsonDecode(s) as Map<String, dynamic>;
      return m.map((k, v) => MapEntry(k, v.toString()));
    }).toList();
  }

  bool isFavorite(String link) => favorites.any((f) => f['link'] == link);

  Future<void> toggleFavorite({
    required String title,
    required String link,
    String snippet = '',
  }) async {
    final list = favorites;
    final idx = list.indexWhere((f) => f['link'] == link);
    if (idx >= 0) {
      list.removeAt(idx);
    } else {
      list.insert(0, {'title': title, 'link': link, 'snippet': snippet});
    }
    await _prefs.setStringList(
      _kFavorites,
      list.map((f) => jsonEncode(f)).toList(),
    );
  }
}
