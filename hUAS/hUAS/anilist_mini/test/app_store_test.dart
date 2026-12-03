import 'package:anilist_mini/services/app_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('AppStore', () {
    test('persists favorites and theme across store instances', () async {
      final first = AppStore();
      await first.initialize();
      await first.setFavorite(
        42,
        true,
        animeJson: {'mal_id': 42, 'title': 'Example'},
      );
      await first.setThemeMode(ThemeMode.dark);

      final next = AppStore();
      await next.initialize();

      expect(next.isFavorite(42), isTrue);
      expect(next.favoriteAnimeJson[42], {'mal_id': 42, 'title': 'Example'});
      expect(next.themeMode, ThemeMode.dark);
    });

    test('deduplicates and bounds recent search history', () async {
      final store = AppStore();
      await store.initialize();
      await store.addSearchQuery('  Naruto  ');
      await store.addSearchQuery('One Piece');
      await store.addSearchQuery('naruto');

      expect(store.searchHistory, ['naruto', 'One Piece']);
      await store.clearSearchHistory();
      expect(store.searchHistory, isEmpty);
    });

    test('persists watchlist status and episode progress', () async {
      final store = AppStore();
      await store.initialize();
      await store.setWatchlistStatus(7, WatchlistStatus.watching);
      await store.setWatchProgress(7, 5);

      final restored = AppStore();
      await restored.initialize();

      expect(restored.watchlistEntries[7]?.status, WatchlistStatus.watching);
      expect(restored.watchlistEntries[7]?.progress, 5);
    });

    test(
      'preserves cached JSON and timestamp under its exact query key',
      () async {
        final store = AppStore();
        await store.initialize();
        final cachedAt = DateTime.utc(2025, 2, 3, 4, 5, 6);
        await store.cacheApiResponse('search:naruto', {
          'data': [
            {'mal_id': 1},
          ],
          'pagination': {'last_visible_page': 3},
        }, cachedAt: cachedAt);

        final restored = AppStore();
        await restored.initialize();

        expect(restored.getCachedApiResponse('search:naruto')?.json, {
          'data': [
            {'mal_id': 1},
          ],
          'pagination': {'last_visible_page': 3},
        });
        expect(
          restored.getCachedApiResponse('search:naruto')?.cachedAt,
          cachedAt,
        );
        expect(restored.getCachedApiResponse('search:one-piece'), isNull);
      },
    );

    test(
      'storage initialization failure retains usable in-memory state',
      () async {
        final store = AppStore(
          preferencesLoader: () async =>
              throw StateError('storage unavailable'),
        );
        await store.initialize();
        await store.setFavorite(3, true);
        await store.setThemeMode(ThemeMode.light);
        await store.addSearchQuery('Bleach');
        await store.setWatchProgress(3, 2);
        await store.cacheApiResponse('top', {'data': []});
        expect(store.isFavorite(3), isTrue);
        expect(store.themeMode, ThemeMode.light);
        expect(store.searchHistory, ['Bleach']);
        expect(store.watchlistEntries[3]?.progress, 2);
        expect(store.getCachedApiResponse('top')?.json, {'data': []});
      },
    );

    test(
      'disposing during initialization does not notify a dead notifier',
      () async {
        final store = AppStore();
        final initialization = store.initialize();
        store.dispose();
        await expectLater(initialization, completes);
      },
    );

    test('toggling a favorite removes its stored JSON', () async {
      final store = AppStore();
      await store.initialize();
      expect(await store.toggleFavorite(9, animeJson: {'mal_id': 9}), isTrue);
      expect(await store.toggleFavorite(9), isFalse);
      expect(store.isFavorite(9), isFalse);
      expect(store.favoriteAnimeJson, isEmpty);
    });
  });
}
