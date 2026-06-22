import 'package:flutter/material.dart';

import 'storage.dart';
import 'tiles.dart';

/// Kaydedilen favori sonuçların listesi.
class FavoritesPage extends StatefulWidget {
  final LocalStore store;
  const FavoritesPage({super.key, required this.store});

  @override
  State<FavoritesPage> createState() => _FavoritesPageState();
}

class _FavoritesPageState extends State<FavoritesPage> {
  @override
  Widget build(BuildContext context) {
    final favs = widget.store.favorites;
    return Scaffold(
      appBar: AppBar(title: const Text('Favoriler')),
      body: favs.isEmpty
          ? const Center(child: Text('Henüz favori eklemediniz.'))
          : ListView.separated(
              itemCount: favs.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (ctx, i) {
                final f = favs[i];
                return ListTile(
                  onTap: () => openLink(ctx, f['link'] ?? ''),
                  title: Text(f['title'] ?? ''),
                  subtitle: (f['snippet'] ?? '').isNotEmpty
                      ? Text(f['snippet']!,
                          maxLines: 2, overflow: TextOverflow.ellipsis)
                      : null,
                  trailing: IconButton(
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () async {
                      await widget.store.toggleFavorite(
                        title: f['title'] ?? '',
                        link: f['link'] ?? '',
                      );
                      setState(() {});
                    },
                  ),
                );
              },
            ),
    );
  }
}
