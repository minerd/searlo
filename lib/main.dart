import 'dart:async';
import 'package:flutter/material.dart';

import 'apiserpent_client.dart';
import 'favorites_page.dart';
import 'google_suggest.dart';
import 'models.dart';
import 'result_views.dart';
import 'search_provider.dart';
import 'searlo_client.dart';
import 'serpshot_client.dart';
import 'storage.dart';
import 'tiles.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = await LocalStore.open();
  runApp(SearloApp(store: store));
}

class SearloApp extends StatelessWidget {
  final LocalStore store;
  const SearloApp({super.key, required this.store});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Searlo',
      debugShowCheckedModeBanner: false,
      themeMode: ThemeMode.system,
      theme: _buildTheme(Brightness.light),
      darkTheme: _buildTheme(Brightness.dark),
      home: SearchHome(store: store),
    );
  }

  /// Modern, yuvarlatılmış Material 3 teması (açık + koyu).
  ThemeData _buildTheme(Brightness brightness) {
    const seed = Color(0xFF6366F1); // indigo / violet
    final scheme = ColorScheme.fromSeed(
      seedColor: seed,
      brightness: brightness,
    );
    final isDark = brightness == Brightness.dark;

    return ThemeData(
      colorScheme: scheme,
      useMaterial3: true,
      scaffoldBackgroundColor: scheme.surface,
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface,
        surfaceTintColor: scheme.surfaceTint,
        scrolledUnderElevation: 2,
        elevation: 0,
        centerTitle: false,
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: scheme.primary,
        unselectedLabelColor: scheme.onSurfaceVariant,
        indicatorColor: scheme.primary,
        indicatorSize: TabBarIndicatorSize.label,
        dividerColor: Colors.transparent,
        labelStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
        overlayColor: WidgetStatePropertyAll(scheme.primary.withValues(alpha: 0.06)),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: isDark ? scheme.surfaceContainerHigh : scheme.surfaceContainerLow,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        clipBehavior: Clip.antiAlias,
      ),
      chipTheme: ChipThemeData(
        side: BorderSide.none,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      listTileTheme: const ListTileThemeData(
        contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: scheme.outlineVariant.withValues(alpha: 0.4),
        thickness: 1,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }
}

/// Ülke / dil seçenekleri (gl / hl).
const _countries = {
  'tr': 'Türkiye',
  'us': 'ABD',
  'gb': 'İngiltere',
  'de': 'Almanya',
  'fr': 'Fransa',
};
const _languages = {'tr': 'Türkçe', 'en': 'English', 'de': 'Deutsch'};

class SearchHome extends StatefulWidget {
  final LocalStore store;
  const SearchHome({super.key, required this.store});

  @override
  State<SearchHome> createState() => _SearchHomeState();
}

class _SearchHomeState extends State<SearchHome>
    with SingleTickerProviderStateMixin {
  // Seçilebilir SERP sağlayıcıları. Aktif olan ayarlardan değiştirilir.
  final Map<String, SearchProvider> _providers = {
    'searlo': SearloClient(),
    'apiserpent': ApiSerpentClient(),
    'serpshot': SerpShotClient(),
  };
  String _providerKey = 'searlo';
  SearchProvider get _provider => _providers[_providerKey]!;

  // Otomatik tamamlama doğrudan Google'dan (kredisiz, native).
  final _suggest = GoogleSuggest();

  final _ctrl = TextEditingController();
  final _focus = FocusNode();
  late final TabController _tabs;

  String _query = '';
  int _token = 0;
  String _gl = 'tr';
  String _hl = 'tr';
  bool _safe = false;

  List<String> _suggestions = [];
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 5, vsync: this);
    _focus.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _tabs.dispose();
    _ctrl.dispose();
    _focus.dispose();
    _suggest.dispose();
    for (final p in _providers.values) {
      p.dispose();
    }
    super.dispose();
  }

  void _onChanged(String v) {
    _debounce?.cancel();
    if (v.trim().isEmpty) {
      setState(() => _suggestions = []);
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 250), () async {
      final s = await _suggest.fetch(v, hl: _hl);
      if (mounted) setState(() => _suggestions = s);
    });
  }

  void _search(String raw) {
    final q = raw.trim();
    if (q.isEmpty) return;
    _ctrl.text = q;
    _focus.unfocus();
    widget.store.addhistory(q);
    setState(() {
      _query = q;
      _token++;
      _suggestions = [];
    });
  }

  String get _safeParam => _safe ? 'active' : 'off';

  @override
  Widget build(BuildContext context) {
    final showSuggestions = _focus.hasFocus && _suggestions.isNotEmpty;
    final showHistory = _focus.hasFocus &&
        _ctrl.text.trim().isEmpty &&
        widget.store.history.isNotEmpty;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 8,
        title: _SearchField(
          controller: _ctrl,
          focusNode: _focus,
          onChanged: _onChanged,
          onSubmitted: _search,
          onClear: () => setState(() {
            _ctrl.clear();
            _suggestions = [];
          }),
        ),
        actions: [
          ValueListenableBuilder<int?>(
            valueListenable: _provider.credits,
            builder: (_, credits, __) => credits == null
                ? const SizedBox.shrink()
                : Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Chip(
                        visualDensity: VisualDensity.compact,
                        avatar: const Icon(Icons.toll, size: 16),
                        label: Text('$credits'),
                      ),
                    ),
                  ),
          ),
          IconButton(
            tooltip: 'Favoriler',
            icon: const Icon(Icons.favorite_border),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                  builder: (_) => FavoritesPage(store: widget.store)),
            ),
          ),
          IconButton(
            tooltip: 'Ülke / dil',
            icon: const Icon(Icons.tune),
            onPressed: _openSettings,
          ),
        ],
        bottom: TabBar(
          controller: _tabs,
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          tabs: const [
            Tab(text: 'Web', icon: Icon(Icons.public)),
            Tab(text: 'Görseller', icon: Icon(Icons.image)),
            Tab(text: 'Haberler', icon: Icon(Icons.article)),
            Tab(text: 'Video', icon: Icon(Icons.smart_display)),
            Tab(text: 'Alışveriş', icon: Icon(Icons.shopping_bag)),
          ],
        ),
      ),
      body: Stack(
        children: [
          TabBarView(
            controller: _tabs,
            children: [
              ResultsTab<OrganicResult>(
                searchToken: _token,
                query: _query,
                grid: false,
                fetch: (p) => _provider.web(_query,
                    page: p, gl: _gl, hl: _hl, safe: _safeParam),
                itemBuilder: (c, r) => OrganicTile(r, widget.store),
              ),
              ResultsTab<ImageResult>(
                searchToken: _token,
                query: _query,
                grid: true,
                fetch: (p) =>
                    _provider.images(_query, page: p, gl: _gl, hl: _hl),
                itemBuilder: (c, r) => ImageCell(r),
              ),
              ResultsTab<NewsResult>(
                searchToken: _token,
                query: _query,
                fetch: (p) => _provider.news(_query, page: p, gl: _gl, hl: _hl),
                itemBuilder: (c, r) => NewsTile(r, widget.store),
              ),
              ResultsTab<VideoResult>(
                searchToken: _token,
                query: _query,
                fetch: (p) =>
                    _provider.videos(_query, page: p, gl: _gl, hl: _hl),
                itemBuilder: (c, r) => VideoTile(r, widget.store),
              ),
              ResultsTab<ShoppingResult>(
                searchToken: _token,
                query: _query,
                fetch: (p) =>
                    _provider.shopping(_query, page: p, gl: _gl, hl: _hl),
                itemBuilder: (c, r) => ShoppingTile(r, widget.store),
              ),
            ],
          ),
          if (showSuggestions || showHistory)
            // Panel, arama alanının "tap region"ına dahil edilir; böylece
            // bir öneriye dokunmak alanın odağını düşürmez ve onTap çalışır.
            TextFieldTapRegion(
              child: _SuggestionPanel(
                title: showHistory ? 'Geçmiş' : null,
                items: showHistory ? widget.store.history : _suggestions,
                icon: showHistory ? Icons.history : Icons.search,
                onTap: _search,
                onClearHistory: showHistory
                    ? () async {
                        await widget.store.clearHistory();
                        setState(() {});
                      }
                    : null,
              ),
            ),
        ],
      ),
    );
  }

  void _openSettings() {
    showModalBottomSheet(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setSheet) => Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Sağlayıcı', style: Theme.of(ctx).textTheme.titleSmall),
              Wrap(
                spacing: 8,
                children: _providers.entries.map((e) {
                  final configured = e.value.isConfigured;
                  return ChoiceChip(
                    avatar: Icon(
                      configured ? Icons.check_circle : Icons.key_off,
                      size: 16,
                      color: configured ? Colors.green : Colors.orange,
                    ),
                    label: Text(e.value.name),
                    selected: _providerKey == e.key,
                    onSelected: (_) {
                      setSheet(() {});
                      setState(() {
                        _providerKey = e.key;
                        if (_query.isNotEmpty) _token++;
                      });
                    },
                  );
                }).toList(),
              ),
              if (!_provider.isConfigured)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    '⚠️ Bu sağlayıcının anahtarı tanımlı değil '
                    '(--dart-define ile verin).',
                    style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                        color: Theme.of(ctx).colorScheme.error),
                  ),
                ),
              const SizedBox(height: 12),
              Text('Ülke (gl)', style: Theme.of(ctx).textTheme.titleSmall),
              Wrap(
                spacing: 8,
                children: _countries.entries
                    .map((e) => ChoiceChip(
                          label: Text(e.value),
                          selected: _gl == e.key,
                          onSelected: (_) {
                            setSheet(() {});
                            setState(() => _gl = e.key);
                          },
                        ))
                    .toList(),
              ),
              const SizedBox(height: 12),
              Text('Dil (hl)', style: Theme.of(ctx).textTheme.titleSmall),
              Wrap(
                spacing: 8,
                children: _languages.entries
                    .map((e) => ChoiceChip(
                          label: Text(e.value),
                          selected: _hl == e.key,
                          onSelected: (_) {
                            setSheet(() {});
                            setState(() => _hl = e.key);
                          },
                        ))
                    .toList(),
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Güvenli arama'),
                value: _safe,
                onChanged: (v) {
                  setSheet(() {});
                  setState(() => _safe = v);
                },
              ),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton(
                  onPressed: () {
                    Navigator.pop(ctx);
                    if (_query.isNotEmpty) setState(() => _token++);
                  },
                  child: const Text('Uygula'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SearchField extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final ValueChanged<String> onChanged;
  final ValueChanged<String> onSubmitted;
  final VoidCallback onClear;

  const _SearchField({
    required this.controller,
    required this.focusNode,
    required this.onChanged,
    required this.onSubmitted,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      focusNode: focusNode,
      textInputAction: TextInputAction.search,
      onChanged: onChanged,
      onSubmitted: onSubmitted,
      decoration: InputDecoration(
        hintText: 'Searlo ile ara…',
        prefixIcon: const Icon(Icons.search),
        suffixIcon: controller.text.isEmpty
            ? null
            : IconButton(icon: const Icon(Icons.close), onPressed: onClear),
        filled: true,
        fillColor: Theme.of(context).colorScheme.surface,
        contentPadding: EdgeInsets.zero,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(24),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }
}

class _SuggestionPanel extends StatelessWidget {
  final String? title;
  final List<String> items;
  final IconData icon;
  final ValueChanged<String> onTap;
  final VoidCallback? onClearHistory;

  const _SuggestionPanel({
    this.title,
    required this.items,
    required this.icon,
    required this.onTap,
    this.onClearHistory,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      elevation: 4,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 360),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (title != null)
              ListTile(
                dense: true,
                title: Text(title!,
                    style: Theme.of(context).textTheme.labelMedium),
                trailing: onClearHistory == null
                    ? null
                    : TextButton(
                        onPressed: onClearHistory,
                        child: const Text('Temizle')),
              ),
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: items.length,
                itemBuilder: (c, i) => ListTile(
                  dense: true,
                  leading: Icon(icon, size: 20),
                  title: Text(items[i]),
                  onTap: () => onTap(items[i]),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
