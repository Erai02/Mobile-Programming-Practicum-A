import 'package:flutter/material.dart';

import '../models/anime_model.dart';
import '../services/anime_service.dart';
import '../services/app_store.dart';
import 'detail_page.dart';

class LibraryPage extends StatelessWidget {
  const LibraryPage({super.key, required this.store, this.service});

  final AppStore store;
  final AnimeService? service;

  void _openDetail(BuildContext context, AnimeModel anime) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            DetailPage(anime: anime, store: store, service: service),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: store,
    builder: (context, _) {
      final favoriteAnime = store.favoriteAnimeJson.entries.map((entry) {
        return entry.value.isEmpty
            ? AnimeModel.fromJson({
                'mal_id': entry.key,
                'title': 'Anime #${entry.key}',
              })
            : AnimeModel.fromJson(entry.value);
      }).toList();
      final watchlist = store.watchlistEntries.entries.toList();
      return DefaultTabController(
        length: 2,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('Koleksi Saya'),
            bottom: const TabBar(
              tabs: [
                Tab(text: 'Favorit'),
                Tab(text: 'Watchlist'),
              ],
            ),
          ),
          body: TabBarView(
            children: [
              favoriteAnime.isEmpty
                  ? const _EmptyLibrary(message: 'Belum ada anime favorit.')
                  : ListView.builder(
                      itemCount: favoriteAnime.length,
                      itemBuilder: (context, index) {
                        final anime = favoriteAnime[index];
                        return ListTile(
                          onTap: () => _openDetail(context, anime),
                          leading: const Icon(
                            Icons.favorite,
                            color: Colors.pink,
                          ),
                          title: Text(anime.title),
                          subtitle: Text(
                            '${anime.type} • ${anime.score.toStringAsFixed(1)}',
                          ),
                          trailing: IconButton(
                            tooltip: 'Hapus dari favorit',
                            onPressed: () => store.setFavorite(anime.id, false),
                            icon: const Icon(Icons.delete_outline),
                          ),
                        );
                      },
                    ),
              watchlist.isEmpty
                  ? const _EmptyLibrary(message: 'Watchlist masih kosong.')
                  : ListView.builder(
                      itemCount: watchlist.length,
                      itemBuilder: (context, index) {
                        final item = watchlist[index];
                        final anime = item.value.animeJson == null
                            ? AnimeModel.fromJson({
                                'mal_id': item.key,
                                'title': 'Anime #${item.key}',
                              })
                            : AnimeModel.fromJson(item.value.animeJson!);
                        return ListTile(
                          onTap: () => _openDetail(context, anime),
                          leading: const Icon(Icons.playlist_play),
                          title: Text(anime.title),
                          subtitle: Text(
                            '${_statusLabel(item.value.status)} • episode ${item.value.progress}',
                          ),
                          trailing: IconButton(
                            tooltip: 'Hapus dari watchlist',
                            onPressed: () =>
                                store.removeWatchlistEntry(item.key),
                            icon: const Icon(Icons.delete_outline),
                          ),
                        );
                      },
                    ),
            ],
          ),
        ),
      );
    },
  );

  String _statusLabel(WatchlistStatus status) => switch (status) {
    WatchlistStatus.planToWatch => 'Akan ditonton',
    WatchlistStatus.watching => 'Sedang ditonton',
    WatchlistStatus.completed => 'Selesai',
    WatchlistStatus.onHold => 'Ditunda',
    WatchlistStatus.dropped => 'Dihentikan',
  };
}

class _EmptyLibrary extends StatelessWidget {
  const _EmptyLibrary({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.inventory_2_outlined, size: 52),
        const SizedBox(height: 12),
        Text(message),
      ],
    ),
  );
}
