import 'dart:async';

import 'package:anilist_mini/models/anime_filter.dart';
import 'package:anilist_mini/models/anime_model.dart';
import 'package:anilist_mini/pages/home_page.dart';
import 'package:anilist_mini/services/anime_service.dart';
import 'package:anilist_mini/services/app_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

AnimeModel anime(int id, String title) =>
    AnimeModel.fromJson({'mal_id': id, 'title': title});

class CatalogService extends AnimeService {
  CatalogService({this.pageSize = 1, this.lastPage = 2});

  final int pageSize;
  final int lastPage;
  final calls = <({String query, int page, AnimeFilter filter})>[];
  final topPages = <int>[];
  bool offline = false;
  final pending = <String, Completer<AnimePage>>{};
  @override
  Future<AnimePage> fetchTopAnimePage({int page = 1}) {
    topPages.add(page);
    return fetchAnimePage(
      page: page,
      filter: const AnimeFilter(orderBy: AnimeOrderBy.score),
    );
  }

  @override
  Future<AnimePage> fetchAnimePage({
    String query = '',
    int page = 1,
    AnimeFilter filter = const AnimeFilter(),
  }) async {
    calls.add((query: query, page: page, filter: filter));
    if (offline) throw const AnimeException('Offline');
    if (pending.containsKey(query)) return pending[query]!.future;
    return AnimePage(
      items: List.generate(
        pageSize,
        (index) => anime(
          (page - 1) * pageSize + index + 1,
          query.isEmpty
              ? 'Anime ${(page - 1) * pageSize + index + 1}'
              : '$query ${(page - 1) * pageSize + index + 1}',
        ),
      ),
      hasNextPage: page < lastPage,
      page: page,
    );
  }
}

Future<void> search(WidgetTester tester, String query) async {
  await tester.enterText(find.byType(TextField).first, query);
  await tester.tap(find.text('Cari'));
  await tester.pump();
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('top anime starts with descending score ordering', (
    tester,
  ) async {
    final service = CatalogService();
    await tester.pumpWidget(MaterialApp(home: HomePage(service: service)));
    await tester.pumpAndSettle();

    expect(service.topPages, [1]);
    expect(service.calls.first.query, isEmpty);
    expect(service.calls.first.filter.orderBy, AnimeOrderBy.score);
    expect(service.calls.first.filter.descending, isTrue);
  });

  testWidgets('pagination keeps submitted query instead of draft text', (
    tester,
  ) async {
    final service = CatalogService();
    await tester.pumpWidget(MaterialApp(home: HomePage(service: service)));
    await tester.pumpAndSettle();
    await search(tester, 'Naruto');
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'draft');
    await tester.tap(find.text('Muat lebih banyak'));
    await tester.pumpAndSettle();
    expect(service.calls.last.query, 'Naruto');
    expect(service.calls.last.page, 2);
    expect(find.text('Naruto 1'), findsOneWidget);
    expect(find.text('Naruto 2'), findsOneWidget);
  });
  testWidgets('loading another page keeps the grid scroll position', (
    tester,
  ) async {
    final service = CatalogService(pageSize: 25, lastPage: 3);
    await tester.pumpWidget(MaterialApp(home: HomePage(service: service)));
    await tester.pumpAndSettle();

    final scrollable = find.descendant(
      of: find.byType(GridView),
      matching: find.byType(Scrollable),
    );
    await tester.scrollUntilVisible(
      find.text('Muat lebih banyak'),
      400,
      scrollable: scrollable,
    );
    await tester.pumpAndSettle();
    final offsetBeforeLoading = tester
        .state<ScrollableState>(scrollable)
        .position
        .pixels;
    expect(offsetBeforeLoading, greaterThan(0));

    await tester.tap(find.text('Muat lebih banyak'));
    await tester.pumpAndSettle();

    expect(service.calls.last.page, 2);
    expect(
      tester.state<ScrollableState>(scrollable).position.pixels,
      closeTo(offsetBeforeLoading, 0.1),
    );
    await tester.scrollUntilVisible(
      find.text('Anime 26'),
      400,
      scrollable: scrollable,
    );
    expect(find.text('Anime 26'), findsOneWidget);
  });

  testWidgets('back to top returns to the first anime without reloading', (
    tester,
  ) async {
    final service = CatalogService(pageSize: 25, lastPage: 3);
    addTearDown(service.close);
    await tester.pumpWidget(MaterialApp(home: HomePage(service: service)));
    await tester.pumpAndSettle();
    final backToTop = find.byTooltip('Kembali ke atas');
    expect(backToTop, findsNothing);

    final scrollable = find.descendant(
      of: find.byType(GridView),
      matching: find.byType(Scrollable),
    );
    await tester.scrollUntilVisible(
      find.text('Muat lebih banyak'),
      400,
      scrollable: scrollable,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Muat lebih banyak'));
    await tester.pumpAndSettle();
    expect(backToTop, findsOneWidget);

    final before = tester.state<ScrollableState>(scrollable).position.pixels;
    final callsBefore = service.calls.length;
    expect(before, greaterThan(0));
    await tester.tap(backToTop);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final during = tester.state<ScrollableState>(scrollable).position.pixels;
    expect(during, greaterThan(0));
    expect(during, lessThan(before));
    await tester.pump(const Duration(milliseconds: 300));
    final stillAnimating = tester
        .state<ScrollableState>(scrollable)
        .position
        .pixels;
    expect(stillAnimating, greaterThan(0));
    expect(stillAnimating, lessThan(during));
    await tester.pumpAndSettle();

    expect(tester.state<ScrollableState>(scrollable).position.pixels, 0);
    expect(find.text('Anime 1').hitTestable(), findsOneWidget);
    expect(backToTop, findsNothing);
    expect(service.calls.length, callsBefore);
    await tester.scrollUntilVisible(
      find.text('Anime 26'),
      400,
      scrollable: scrollable,
    );
    await tester.pumpAndSettle();
    expect(find.text('Anime 26'), findsOneWidget);
    expect(backToTop, findsOneWidget);
    expect(service.calls.length, callsBefore);
    await tester.tap(backToTop);
    await tester.pumpAndSettle();
    expect(tester.state<ScrollableState>(scrollable).position.pixels, 0);
    expect(service.calls.length, callsBefore);
    expect(tester.takeException(), isNull);
  });

  testWidgets('new search starts at the top after loading more', (
    tester,
  ) async {
    final service = CatalogService(pageSize: 25);
    await tester.pumpWidget(MaterialApp(home: HomePage(service: service)));
    await tester.pumpAndSettle();
    final scrollable = find.descendant(
      of: find.byType(GridView),
      matching: find.byType(Scrollable),
    );
    await tester.scrollUntilVisible(
      find.text('Muat lebih banyak'),
      400,
      scrollable: scrollable,
    );
    await tester.tap(find.text('Muat lebih banyak'));
    await tester.pumpAndSettle();
    expect(
      tester.state<ScrollableState>(scrollable).position.pixels,
      greaterThan(0),
    );

    await search(tester, 'Naruto');
    await tester.pumpAndSettle();

    expect(tester.state<ScrollableState>(scrollable).position.pixels, 0);
    expect(find.text('Naruto 1'), findsOneWidget);
    expect(find.text('Anime 26'), findsNothing);
  });

  testWidgets('refresh uses submitted query rather than draft', (tester) async {
    final service = CatalogService();
    await tester.pumpWidget(MaterialApp(home: HomePage(service: service)));
    await tester.pumpAndSettle();
    await search(tester, 'Naruto');
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'draft');
    await tester.tap(find.byTooltip('Refresh anime populer'));
    await tester.pumpAndSettle();
    expect(service.calls.last.query, 'Naruto');
  });

  testWidgets('offline cache is exact and never shows a previous query', (
    tester,
  ) async {
    final service = CatalogService();
    final store = AppStore();
    await tester.pumpWidget(
      MaterialApp(
        home: HomePage(service: service, store: store),
      ),
    );
    await tester.pumpAndSettle();
    await search(tester, 'Naruto');
    await tester.pumpAndSettle();
    service.offline = true;
    await tester.tap(find.byTooltip('Refresh anime populer'));
    await tester.pumpAndSettle();
    expect(find.text('Naruto 1'), findsOneWidget);
    expect(find.textContaining('Mode offline'), findsOneWidget);
    await search(tester, 'Unknown');
    await tester.pumpAndSettle();
    expect(find.text('Naruto 1'), findsNothing);
    expect(find.text('Data gagal dimuat'), findsOneWidget);
  });
  testWidgets('late response cannot replace newer results or cache keys', (
    tester,
  ) async {
    final service = CatalogService();
    final store = AppStore();
    service.pending['old'] = Completer<AnimePage>();
    await tester.pumpWidget(
      MaterialApp(
        home: HomePage(service: service, store: store),
      ),
    );
    await tester.pumpAndSettle();
    await search(tester, 'old');
    await search(tester, 'new');
    await tester.pumpAndSettle();
    service.pending['old']!.complete(
      AnimePage(items: [anime(40, 'OLD')], hasNextPage: false, page: 1),
    );
    await tester.pumpAndSettle();
    expect(find.text('new 1'), findsOneWidget);
    expect(find.text('OLD'), findsNothing);
    service.offline = true;
    await tester.tap(find.byTooltip('Refresh anime populer'));
    await tester.pumpAndSettle();
    expect(find.text('new 1'), findsOneWidget);
  });
  for (final size in [
    const Size(800, 600),
    const Size(320, 640),
    const Size(640, 320),
  ]) {
    testWidgets('filter fields have natural spacing at $size', (tester) async {
      await tester.binding.setSurfaceSize(size);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final service = CatalogService();
      await tester.pumpWidget(MaterialApp(home: HomePage(service: service)));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Filter anime'));
      await tester.pumpAndSettle();

      final fields = ['Tipe', 'Status', 'Genre', 'Tahun tayang', 'Urutkan'].map(
        (label) {
          final field = find.byWidgetPredicate(
            (widget) =>
                widget is InputDecorator &&
                widget.decoration.labelText == label,
          );
          expect(field, findsOneWidget);
          return tester.getRect(field);
        },
      ).toList();
      for (var i = 1; i < fields.length; i++) {
        expect(
          fields[i].top - fields[i - 1].bottom,
          closeTo(16, 0.1),
          reason: 'Adjacent filter fields should have a consistent 16 px gap.',
        );
      }

      final apply = find.text('Terapkan filter');
      await tester.ensureVisible(apply);
      await tester.pumpAndSettle();
      await tester.tap(apply);
      await tester.pumpAndSettle();
      expect(find.text('Filter dan pengurutan'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('history selection repeats query and filter persists in sheet', (
    tester,
  ) async {
    final service = CatalogService();
    final store = AppStore();
    await store.addSearchQuery('Saved');
    await tester.pumpWidget(
      MaterialApp(
        home: HomePage(service: service, store: store),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Saved'));
    await tester.pumpAndSettle();
    expect(service.calls.last.query, 'Saved');
    await tester.tap(find.byTooltip('Filter anime'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('filter-type')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Movie').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Terapkan filter'));
    await tester.pumpAndSettle();
    expect(service.calls.last.filter.type, 'Movie');
    await tester.tap(find.byTooltip('Filter anime'));
    await tester.pumpAndSettle();
    expect(find.text('Movie'), findsOneWidget);
  });
  testWidgets('narrow portrait and landscape have no layout exceptions', (
    tester,
  ) async {
    for (final size in [const Size(320, 640), const Size(640, 320)]) {
      await tester.binding.setSurfaceSize(size);
      await tester.pumpWidget(
        MaterialApp(
          home: HomePage(key: UniqueKey(), service: CatalogService()),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
    await tester.binding.setSurfaceSize(null);
  });
}
