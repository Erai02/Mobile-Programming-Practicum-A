import 'package:anilist_mini/models/anime_filter.dart';
import 'package:anilist_mini/models/anime_model.dart';
import 'package:anilist_mini/pages/home_page.dart';
import 'package:anilist_mini/services/anime_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const sampleAnime = AnimeModel(
  id: 5114,
  title: 'Fullmetal Alchemist: Brotherhood',
  imageUrl: '',
  score: 9.1,
  episodes: 64,
  synopsis: 'Sinopsis contoh.',
  status: 'Finished Airing',
  genres: ['Action'],
  type: 'TV',
  year: 2009,
);

class FakeAnimeService extends AnimeService {
  FakeAnimeService({this.top = const [sampleAnime], this.search = const []})
    : super(requestInterval: Duration.zero);
  final List<AnimeModel> top;
  final List<AnimeModel> search;

  @override
  Future<List<AnimeModel>> fetchTopAnime() async => top;

  @override
  Future<List<AnimeModel>> searchAnime(String query) async => search;

  @override
  Future<AnimePage> fetchTopAnimePage({int page = 1}) =>
      fetchAnimePage(page: page);

  @override
  Future<AnimePage> fetchAnimePage({
    String query = '',
    int page = 1,
    AnimeFilter filter = const AnimeFilter(),
  }) async => AnimePage(
    items: query.isEmpty ? top : search,
    hasNextPage: false,
    page: page,
  );
}

Widget testApp(AnimeService service) =>
    MaterialApp(home: HomePage(service: service));

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('menampilkan anime populer dari Future', (tester) async {
    await tester.pumpWidget(testApp(FakeAnimeService()));
    await tester.pumpAndSettle();
    expect(find.text('Top Anime'), findsOneWidget);
    expect(find.text('Fullmetal Alchemist: Brotherhood'), findsOneWidget);
    expect(find.text('9.1'), findsOneWidget);
  });

  testWidgets('kolom pencarian dapat dibersihkan dengan tombol hapus', (
    tester,
  ) async {
    await tester.pumpWidget(testApp(FakeAnimeService()));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Naruto');
    await tester.pump();
    expect(find.byTooltip('Hapus pencarian'), findsOneWidget);
    await tester.tap(find.byTooltip('Hapus pencarian'));
    await tester.pump();
    expect(find.text('Naruto'), findsNothing);
  });

  testWidgets('pencarian kosong menampilkan empty state', (tester) async {
    await tester.pumpWidget(testApp(FakeAnimeService()));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'tidakada');
    await tester.tap(find.text('Cari'));
    await tester.pumpAndSettle();
    expect(find.text('Anime tidak ditemukan'), findsOneWidget);
  });
}
