import 'dart:async';

import 'package:anilist_mini/models/anime_model.dart';
import 'package:anilist_mini/pages/detail_page.dart';
import 'package:anilist_mini/services/anime_service.dart';
import 'package:anilist_mini/services/app_store.dart';
import 'package:anilist_mini/services/reminder_service.dart';
import 'package:anilist_mini/widgets/safe_anime_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

final initialAnime = AnimeModel.fromJson({
  'mal_id': 42,
  'title': 'Known anime',
  'synopsis': 'Available offline synopsis.',
  'episodes': 2,
});

class DetailService extends AnimeService {
  DetailService({this.error, this.detail, this.recommendations = const []});
  final Object? error;
  final AnimeModel? detail;
  final List<AnimeModel> recommendations;
  final List<int> requestedIds = [];

  @override
  Future<AnimeModel> fetchAnimeDetail(int id) async {
    requestedIds.add(id);
    if (error != null) throw error!;
    return detail ?? (id == 42 ? initialAnime : recommendations.first);
  }

  @override
  Future<List<AnimeModel>> fetchRecommendations(int id) async =>
      id == 42 ? recommendations : [];
}

class PendingDetailService extends AnimeService {
  PendingDetailService(this.result);
  final Future<AnimeModel> result;

  @override
  Future<AnimeModel> fetchAnimeDetail(int id) => result;

  @override
  Future<List<AnimeModel>> fetchRecommendations(int id) async => [];
}

class PendingReminderPlatform implements ReminderPlatform {
  final ids = <int>{42};
  bool initialized = false;
  bool failQuery = false;
  int? cancelledId;

  @override
  Future<void> initialize() async {
    initialized = true;
  }

  @override
  Future<Set<int>> pendingIds() async {
    if (!initialized || failQuery) {
      throw StateError('Cannot query reminders');
    }
    return ids;
  }

  @override
  Future<bool> requestPermission() async => true;

  @override
  Future<void> cancel(int id) async {
    if (!initialized) throw StateError('Not initialized');
    cancelledId = id;
    ids.remove(id);
  }

  @override
  Future<void> schedule({
    required int id,
    required String title,
    required String body,
    required DateTime at,
  }) async {
    ids.add(id);
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets(
    'reopened detail reads pending reminder and can cancel it',
    (tester) async {
      final platform = PendingReminderPlatform();
      Future<void> open() => tester.pumpWidget(
        MaterialApp(
          home: DetailPage(
            anime: initialAnime,
            service: DetailService(),
            reminderService: ReminderService(platform: platform),
          ),
        ),
      );
      await open();
      await tester.pumpAndSettle();
      expect(find.text('Batalkan pengingat'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await open();
      await tester.pumpAndSettle();
      expect(find.text('Batalkan pengingat'), findsOneWidget);
      await tester.tap(find.byKey(const Key('reminder-toggle')));
      await tester.pumpAndSettle();
      expect(platform.cancelledId, 42);
      expect(find.text('Atur pengingat'), findsOneWidget);
    },
    variant: const TargetPlatformVariant(<TargetPlatform>{
      TargetPlatform.android,
    }),
  );

  testWidgets(
    'pending query failure does not advertise no reminder and retries',
    (tester) async {
      final platform = PendingReminderPlatform()..failQuery = true;
      await tester.pumpWidget(
        MaterialApp(
          home: DetailPage(
            anime: initialAnime,
            service: DetailService(),
            reminderService: ReminderService(platform: platform),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Atur pengingat'), findsNothing);
      expect(find.text('Coba periksa pengingat'), findsOneWidget);
      platform.failQuery = false;
      await tester.tap(find.byKey(const Key('reminder-toggle')));
      await tester.pumpAndSettle();
      expect(find.text('Batalkan pengingat'), findsOneWidget);
    },
    variant: const TargetPlatformVariant(<TargetPlatform>{
      TargetPlatform.android,
    }),
  );

  testWidgets('thrown external link launcher error shows feedback', (
    tester,
  ) async {
    const channel = MethodChannel('plugins.flutter.io/url_launcher');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          if (call.method == 'launch') {
            throw PlatformException(code: 'unavailable');
          }
          return null;
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null),
    );
    final linked = AnimeModel.fromJson({
      'mal_id': 42,
      'title': 'Known anime',
      'url': 'https://example.com/anime/42',
    });
    await tester.pumpWidget(
      MaterialApp(
        home: DetailPage(
          anime: linked,
          service: DetailService(detail: linked),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(const Key('external-link:https://example.com/anime/42')),
    );
    await tester.tap(
      find.byKey(const Key('external-link:https://example.com/anime/42')),
    );
    await tester.pumpAndSettle();
    expect(find.text('Tautan tidak dapat dibuka.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('keeps the supplied anime visible while detail is loading', (
    tester,
  ) async {
    final gate = Completer<AnimeModel>();
    await tester.pumpWidget(
      MaterialApp(
        home: DetailPage(
          anime: initialAnime,
          service: PendingDetailService(gate.future),
        ),
      ),
    );

    expect(find.text('Known anime'), findsOneWidget);
    expect(find.text('Available offline synopsis.'), findsOneWidget);
    gate.complete(initialAnime);
    await tester.pumpAndSettle();
  });

  testWidgets('favorite and watchlist controls update app state', (
    tester,
  ) async {
    final store = AppStore();
    await tester.pumpWidget(
      MaterialApp(
        home: DetailPage(
          anime: initialAnime,
          store: store,
          service: DetailService(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('favorite-toggle')));
    await tester.pumpAndSettle();
    expect(store.isFavorite(initialAnime.id), isTrue);

    await tester.tap(find.byKey(const Key('watchlist-status')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Watching').last);
    await tester.pumpAndSettle();
    expect(
      store.watchlistEntries[initialAnime.id]?.status,
      WatchlistStatus.watching,
    );

    await tester.enterText(find.byKey(const Key('watch-progress')), '2');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(store.watchlistEntries[initialAnime.id]?.progress, 2);
  });

  testWidgets('recommendations load and open another detail page', (
    tester,
  ) async {
    final recommended = AnimeModel.fromJson({
      'mal_id': 43,
      'title': 'Recommended anime',
    });
    final service = DetailService(recommendations: [recommended]);
    await tester.pumpWidget(
      MaterialApp(
        home: DetailPage(anime: initialAnime, service: service),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Recommended anime'), findsOneWidget);
    await tester.ensureVisible(find.text('Recommended anime'));
    await tester.tap(find.text('Recommended anime'));
    await tester.pumpAndSettle();
    expect(service.requestedIds, [42, 43]);
  });

  testWidgets('uses exact-key cached details on request failure', (
    tester,
  ) async {
    final store = AppStore();
    final cachedAt = DateTime(2025, 4, 5, 12, 30);
    final cachedAnime = AnimeModel.fromJson({
      'mal_id': 42,
      'title': 'Cached anime',
      'synopsis': 'Saved synopsis',
    });
    await store.cacheApiResponse('anime:detail:42', {
      'data': cachedAnime.toJson(),
    }, cachedAt: cachedAt);
    await store.cacheApiResponse('anime:detail:43', {
      'data': {'mal_id': 43, 'title': 'Wrong cache'},
    });

    await tester.pumpWidget(
      MaterialApp(
        home: DetailPage(
          anime: initialAnime,
          store: store,
          service: DetailService(error: StateError('offline')),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Cached anime'), findsOneWidget);
    expect(find.text('Wrong cache'), findsNothing);
    expect(find.textContaining('05/04/2025'), findsOneWidget);
  });

  testWidgets('blocks disallowed detail poster URLs', (tester) async {
    final blocked = AnimeModel.fromJson({
      'mal_id': 42,
      'title': 'Known anime',
      'images': {
        'jpg': {'image_url': 'https://evil.example/poster.jpg'},
      },
    });
    await tester.pumpWidget(
      MaterialApp(
        home: DetailPage(
          anime: initialAnime,
          service: DetailService(detail: blocked),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(SafeAnimeImage), findsOneWidget);
    expect(find.byIcon(Icons.broken_image_outlined), findsOneWidget);
  });

  testWidgets('detail badges adapt to light and dark themes and show raters', (
    tester,
  ) async {
    final ratedAnime = AnimeModel.fromJson({
      'mal_id': 42,
      'title': 'Known anime',
      'score': 8.7,
      'scored_by': 1234,
      'type': 'TV',
      'episodes': 12,
      'year': 2024,
    });

    for (final brightness in [Brightness.light, Brightness.dark]) {
      final scheme = ColorScheme.fromSeed(
        seedColor: Colors.deepPurple,
        brightness: brightness,
      );
      final theme = ThemeData(colorScheme: scheme, useMaterial3: true);
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          darkTheme: theme,
          themeMode: brightness == Brightness.dark
              ? ThemeMode.dark
              : ThemeMode.light,
          home: DetailPage(
            anime: ratedAnime,
            service: DetailService(detail: ratedAnime),
          ),
        ),
      );
      await tester.pumpAndSettle();

      for (final badge in ['TV', '12 episode', '2024']) {
        final badgeContainer = tester.widget<Container>(
          find.byKey(Key('anime-badge:$badge')),
        );
        expect(
          (badgeContainer.decoration! as BoxDecoration).color,
          scheme.surfaceContainerHighest,
        );
        final badgeText = tester.widget<Text>(find.text(badge));
        expect(badgeText.style?.color, scheme.onSurface);
      }
      expect(find.text('1.234 penilai'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('shows detailed metadata and only safe external links', (
    tester,
  ) async {
    final detailedAnime = AnimeModel.fromJson({
      'mal_id': 42,
      'title': 'Known anime',
      'title_english': 'Known in English',
      'title_japanese': '既知のアニメ',
      'title_synonyms': ['Alias one'],
      'url': 'https://example.com/anime/42',
      'trailer': {'url': 'javascript:alert(1)'},
      'source': 'Manga',
      'duration': '24 min per ep',
      'rating': 'PG-13',
      'rank': 7,
      'popularity': 9,
      'members': 100,
      'favorites': 10,
      'aired': {'from': '2025-01-01T00:00:00Z'},
      'studios': [
        {'name': 'Studio One'},
      ],
      'producers': [
        {'name': 'Producer One'},
      ],
      'season': 'spring',
    });
    await tester.pumpWidget(
      MaterialApp(
        home: DetailPage(
          anime: initialAnime,
          service: DetailService(detail: detailedAnime),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('English: Known in English'), findsOneWidget);
    expect(find.text('Japanese: 既知のアニメ'), findsOneWidget);
    expect(find.text('Synonyms: Alias one'), findsOneWidget);
    expect(find.text('Studios: Studio One'), findsOneWidget);
    expect(
      find.byKey(const Key('external-link:https://example.com/anime/42')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('external-link:javascript:alert(1)')),
      findsNothing,
    );
  });
}
