import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'models.dart';
import 'storage.dart';

Future<void> openLink(BuildContext context, String url) async {
  final uri = Uri.tryParse(url);
  if (uri == null) return;
  final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
  if (!ok && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Bağlantı açılamadı.')),
    );
  }
}

/// Favori kalp düğmesi (her tıklamada yerel depoyu günceller).
class FavButton extends StatefulWidget {
  final LocalStore store;
  final String title;
  final String link;
  final String snippet;
  const FavButton({
    super.key,
    required this.store,
    required this.title,
    required this.link,
    this.snippet = '',
  });

  @override
  State<FavButton> createState() => _FavButtonState();
}

class _FavButtonState extends State<FavButton> {
  @override
  Widget build(BuildContext context) {
    final fav = widget.store.isFavorite(widget.link);
    return IconButton(
      icon: Icon(fav ? Icons.favorite : Icons.favorite_border,
          color: fav ? Colors.redAccent : null),
      tooltip: fav ? 'Favorilerden çıkar' : 'Favorilere ekle',
      onPressed: () async {
        await widget.store.toggleFavorite(
          title: widget.title,
          link: widget.link,
          snippet: widget.snippet,
        );
        if (mounted) setState(() {});
      },
    );
  }
}

class OrganicTile extends StatelessWidget {
  final OrganicResult r;
  final LocalStore store;
  const OrganicTile(this.r, this.store, {super.key});

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: () => openLink(context, r.link),
      leading: r.favicon != null
          ? Image.network(r.favicon!, width: 24, height: 24,
              errorBuilder: (_, __, ___) => const Icon(Icons.public, size: 24))
          : const Icon(Icons.public),
      title: Text(r.title, maxLines: 2, overflow: TextOverflow.ellipsis),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(r.displayedLink ?? r.domain,
              style: TextStyle(
                  color: Theme.of(context).colorScheme.primary, fontSize: 12)),
          if (r.snippet.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(r.snippet,
                  maxLines: 3, overflow: TextOverflow.ellipsis),
            ),
        ],
      ),
      trailing: FavButton(
          store: store, title: r.title, link: r.link, snippet: r.snippet),
      isThreeLine: true,
    );
  }
}

class NewsTile extends StatelessWidget {
  final NewsResult r;
  final LocalStore store;
  const NewsTile(this.r, this.store, {super.key});

  @override
  Widget build(BuildContext context) {
    final meta = [r.source, _shortDate(r.date)]
        .where((e) => e != null && e.isNotEmpty)
        .join(' · ');
    return ListTile(
      onTap: () => openLink(context, r.link),
      leading: const Icon(Icons.article_outlined),
      title: Text(r.title, maxLines: 2, overflow: TextOverflow.ellipsis),
      subtitle: Text(meta.isEmpty ? r.snippet : meta,
          maxLines: 2, overflow: TextOverflow.ellipsis),
      trailing: FavButton(store: store, title: r.title, link: r.link),
    );
  }
}

class VideoTile extends StatelessWidget {
  final VideoResult r;
  final LocalStore store;
  const VideoTile(this.r, this.store, {super.key});

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: () => openLink(context, r.link),
      leading: r.thumbnailUrl != null
          ? ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: Image.network(r.thumbnailUrl!, width: 72, height: 48,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) =>
                      const Icon(Icons.play_circle_outline, size: 40)))
          : const Icon(Icons.play_circle_outline, size: 40),
      title: Text(r.title, maxLines: 2, overflow: TextOverflow.ellipsis),
      subtitle: Text([r.source, r.duration].where((e) => e != null).join(' · ')),
      trailing: FavButton(store: store, title: r.title, link: r.link),
    );
  }
}

class ShoppingTile extends StatelessWidget {
  final ShoppingResult r;
  final LocalStore store;
  const ShoppingTile(this.r, this.store, {super.key});

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: () => openLink(context, r.link),
      leading: r.imageUrl != null
          ? Image.network(r.imageUrl!, width: 48, height: 48, fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => const Icon(Icons.shopping_bag_outlined))
          : const Icon(Icons.shopping_bag_outlined),
      title: Text(r.title, maxLines: 2, overflow: TextOverflow.ellipsis),
      subtitle: Text([r.price, r.source].where((e) => e != null).join(' · ')),
      trailing: FavButton(store: store, title: r.title, link: r.link),
    );
  }
}

/// Görsel grid hücresi.
class ImageCell extends StatelessWidget {
  final ImageResult r;
  const ImageCell(this.r, {super.key});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => openLink(context, r.sourceUrl ?? r.imageUrl),
      child: Card(
        clipBehavior: Clip.antiAlias,
        margin: EdgeInsets.zero,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Image.network(r.imageUrl, fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) =>
                      const Center(child: Icon(Icons.broken_image_outlined))),
            ),
            Padding(
              padding: const EdgeInsets.all(4),
              child: Text(r.source ?? r.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11)),
            ),
          ],
        ),
      ),
    );
  }
}

String? _shortDate(String? iso) {
  if (iso == null || iso.isEmpty) return null;
  final d = DateTime.tryParse(iso);
  if (d == null) return iso;
  return '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}';
}
