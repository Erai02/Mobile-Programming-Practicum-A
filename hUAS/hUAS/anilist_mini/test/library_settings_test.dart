import 'package:anilist_mini/models/anime_model.dart';
import 'package:anilist_mini/pages/detail_page.dart';
import 'package:anilist_mini/pages/library_page.dart';
import 'package:anilist_mini/pages/settings_page.dart';
import 'package:anilist_mini/services/anime_service.dart';
import 'package:anilist_mini/services/app_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

final anime = AnimeModel.fromJson({
  'mal_id': 54,
  'title': 'Saved anime',
  'type': 'TV',
  'score': 8.2,
  'episodes': 12,
});

class LibraryFakeService extends AnimeService {
  LibraryFakeService() : super(requestInterval: Duration.zero);

  @override
  Future<AnimeModel> fetchAnimeDetail(int id) async => anime;
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets(
    'favorite opens detail with the same store and injected service',
    (tester) async {
      final store = AppStore();
      await store.setFavorite(anime.id, true, animeJson: anime.toJson());
      final service = LibraryFakeService();

      await tester.pumpWidget(
        MaterialApp(
          home: LibraryPage(store: store, service: service),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text(anime.title));
      await tester.pumpAndSettle();

      final detail = tester.widget<DetailPage>(find.byType(DetailPage));
      expect(detail.anime.id, anime.id);
      expect(detail.store, same(store));
      expect(detail.service, same(service));
      expect(find.byKey(const Key('watchlist-status')), findsOneWidget);
      expect(find.byKey(const Key('watch-progress')), findsOneWidget);
    },
  );

  testWidgets('library delete actions remove favorite and watchlist entries', (
    tester,
  ) async {
    final store = AppStore();
    await store.setFavorite(anime.id, true, animeJson: anime.toJson());
    await store.setWatchlistStatus(
      anime.id,
      WatchlistStatus.watching,
      animeJson: anime.toJson(),
    );
    await store.setWatchProgress(anime.id, 4);

    await tester.pumpWidget(MaterialApp(home: LibraryPage(store: store)));
    await tester.pumpAndSettle();
    expect(find.text(anime.title), findsOneWidget);

    await tester.tap(find.byTooltip('Hapus dari favorit'));
    await tester.pumpAndSettle();
    expect(store.isFavorite(anime.id), isFalse);
    expect(find.text('Belum ada anime favorit.'), findsOneWidget);

    await tester.tap(find.text('Watchlist'));
    await tester.pumpAndSettle();
    expect(find.text('Sedang ditonton • episode 4'), findsOneWidget);
    await tester.tap(find.byTooltip('Hapus dari watchlist'));
    await tester.pumpAndSettle();
    expect(store.watchlistEntries, isEmpty);
    expect(find.text('Watchlist masih kosong.'), findsOneWidget);
  });

  testWidgets(
    'persisted favorites without saved JSON remain visible and removable',
    (tester) async {
      final initial = AppStore();
      await initial.setFavorite(77, true);
      final store = AppStore();
      await store.initialize();
      await tester.pumpWidget(MaterialApp(home: LibraryPage(store: store)));
      await tester.pumpAndSettle();

      expect(find.text('Anime #77'), findsOneWidget);
      await tester.tap(find.byTooltip('Hapus dari favorit'));
      await tester.pumpAndSettle();
      expect(store.isFavorite(77), isFalse);
      final restored = AppStore();
      await restored.initialize();
      expect(restored.isFavorite(77), isFalse);
    },
  );

  testWidgets('watchlist entries without saved JSON still open detail', (
    tester,
  ) async {
    final store = AppStore();
    await store.setWatchlistStatus(99, WatchlistStatus.planToWatch);
    final service = LibraryFakeService();

    await tester.pumpWidget(
      MaterialApp(
        home: LibraryPage(store: store, service: service),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Watchlist'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Anime #99'));
    await tester.pumpAndSettle();

    final detail = tester.widget<DetailPage>(find.byType(DetailPage));
    expect(detail.anime.id, 99);
    expect(detail.store, same(store));
    expect(detail.service, same(service));
  });

  testWidgets('settings theme controls persist system, light, and dark modes', (
    tester,
  ) async {
    final store = AppStore();
    await store.initialize();
    await tester.pumpWidget(MaterialApp(home: SettingsPage(store: store)));

    await tester.tap(find.text('Gelap'));
    await tester.pumpAndSettle();
    expect(store.themeMode, ThemeMode.dark);
    await tester.tap(find.text('Terang'));
    await tester.pumpAndSettle();
    expect(store.themeMode, ThemeMode.light);
    await tester.tap(find.text('Sistem'));
    await tester.pumpAndSettle();
    expect(store.themeMode, ThemeMode.system);
  });

  testWidgets('settings confirms and clears search history and API cache', (
    tester,
  ) async {
    final store = AppStore();
    await store.addSearchQuery('Naruto');
    await store.cacheApiResponse('top', {'data': <dynamic>[]});
    await tester.pumpWidget(MaterialApp(home: SettingsPage(store: store)));

    await tester.tap(find.byKey(const Key('clear-history')));
    await tester.pumpAndSettle();
    expect(find.text('Hapus riwayat?'), findsOneWidget);
    await tester.tap(find.text('Batal'));
    await tester.pumpAndSettle();
    expect(store.searchHistory, ['Naruto']);

    await tester.tap(find.byKey(const Key('clear-history')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirm-clear-history')));
    await tester.pumpAndSettle();
    expect(store.searchHistory, isEmpty);
    expect(find.text('0 pencarian tersimpan'), findsOneWidget);

    await tester.tap(find.byKey(const Key('clear-cache')));
    await tester.pumpAndSettle();
    expect(find.text('Bersihkan cache?'), findsOneWidget);
    await tester.tap(find.byKey(const Key('confirm-clear-cache')));
    await tester.pumpAndSettle();
    expect(store.getCachedApiResponse('top'), isNull);
  });
}
