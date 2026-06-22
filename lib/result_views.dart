import 'package:flutter/material.dart';

import 'models.dart';
import 'searlo_client.dart';

typedef Fetcher<T> = Future<SearchPage<T>> Function(int page);

/// Bir dikey arama sekmesi: yükleme/hata/boş durumlarını, sayfalamayı
/// (sonsuz kaydırma) ve sonuç listesini/gridini yönetir.
class ResultsTab<T> extends StatefulWidget {
  /// Her yeni aramada artar; aynı sorgu tekrar aransa bile yeniden yükletir.
  final int searchToken;
  final String query;
  final Fetcher<T> fetch;
  final Widget Function(BuildContext, T) itemBuilder;
  final bool grid;

  const ResultsTab({
    super.key,
    required this.searchToken,
    required this.query,
    required this.fetch,
    required this.itemBuilder,
    this.grid = false,
  });

  @override
  State<ResultsTab<T>> createState() => _ResultsTabState<T>();
}

class _ResultsTabState<T> extends State<ResultsTab<T>>
    with AutomaticKeepAliveClientMixin {
  final List<T> _items = [];
  SearchMeta? _meta;
  bool _loading = false;
  bool _loadingMore = false;
  String? _error;
  bool _retryable = false;
  int _page = 1;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    if (widget.query.isNotEmpty) _load();
  }

  @override
  void didUpdateWidget(covariant ResultsTab<T> old) {
    super.didUpdateWidget(old);
    if (old.searchToken != widget.searchToken && widget.query.isNotEmpty) {
      _load();
    }
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
      _items.clear();
      _page = 1;
    });
    try {
      final res = await widget.fetch(1);
      if (!mounted) return;
      setState(() {
        _items.addAll(res.items);
        _meta = res.meta;
        _loading = false;
      });
    } on SearloException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.userMessage;
        _retryable = e.retryable;
        _loading = false;
      });
    }
  }

  Future<void> _loadMore() async {
    if (_loadingMore || _loading) return;
    if (_meta?.hasNextPage != true) return;
    setState(() => _loadingMore = true);
    try {
      final next = _page + 1;
      final res = await widget.fetch(next);
      if (!mounted) return;
      setState(() {
        _items.addAll(res.items);
        _meta = res.meta;
        _page = next;
        _loadingMore = false;
      });
    } on SearloException catch (e) {
      if (!mounted) return;
      setState(() => _loadingMore = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.userMessage)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);

    if (widget.query.isEmpty) {
      return const _Centered(
        icon: Icons.search,
        text: 'Aramaya başlamak için yukarıya yazın.',
      );
    }
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return _Centered(
        icon: Icons.error_outline,
        text: _error!,
        actionLabel: _retryable ? 'Tekrar dene' : null,
        onAction: _retryable ? _load : null,
      );
    }
    if (_items.isEmpty) {
      return const _Centered(
        icon: Icons.inbox_outlined,
        text: 'Sonuç bulunamadı.',
      );
    }

    return NotificationListener<ScrollNotification>(
      onNotification: (n) {
        if (n.metrics.pixels >= n.metrics.maxScrollExtent - 400) _loadMore();
        return false;
      },
      child: RefreshIndicator(
        onRefresh: _load,
        child: widget.grid ? _buildGrid() : _buildList(),
      ),
    );
  }

  Widget _buildList() {
    return ListView.separated(
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: _items.length + 1,
      separatorBuilder: (_, __) => const Divider(height: 1),
      itemBuilder: (ctx, i) {
        if (i == _items.length) return _footer();
        return widget.itemBuilder(ctx, _items[i]);
      },
    );
  }

  Widget _buildGrid() {
    return GridView.builder(
      padding: const EdgeInsets.all(8),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 200,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
        childAspectRatio: 0.85,
      ),
      itemCount: _items.length + 1,
      itemBuilder: (ctx, i) {
        if (i == _items.length) {
          return _meta?.hasNextPage == true
              ? const Center(child: Padding(
                  padding: EdgeInsets.all(8), child: CircularProgressIndicator()))
              : const SizedBox.shrink();
        }
        return widget.itemBuilder(ctx, _items[i]);
      },
    );
  }

  Widget _footer() {
    if (_loadingMore) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (_meta?.hasNextPage == true) {
      return Padding(
        padding: const EdgeInsets.all(12),
        child: Center(
          child: OutlinedButton.icon(
            onPressed: _loadMore,
            icon: const Icon(Icons.expand_more),
            label: const Text('Daha fazla yükle'),
          ),
        ),
      );
    }
    return const Padding(
      padding: EdgeInsets.all(16),
      child: Center(child: Text('— sonuçların sonu —')),
    );
  }
}

class _Centered extends StatelessWidget {
  final IconData icon;
  final String text;
  final String? actionLabel;
  final VoidCallback? onAction;
  const _Centered({
    required this.icon,
    required this.text,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48, color: Theme.of(context).colorScheme.outline),
            const SizedBox(height: 12),
            Text(text, textAlign: TextAlign.center),
            if (actionLabel != null) ...[
              const SizedBox(height: 16),
              FilledButton(onPressed: onAction, child: Text(actionLabel!)),
            ],
          ],
        ),
      ),
    );
  }
}
