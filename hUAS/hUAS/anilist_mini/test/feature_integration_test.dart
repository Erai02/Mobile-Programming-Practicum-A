import 'package:anilist_mini/models/anime_filter.dart';
import 'package:anilist_mini/models/anime_model.dart';
import 'package:anilist_mini/pages/home_page.dart';
import 'package:anilist_mini/services/anime_service.dart';
import 'package:anilist_mini/services/app_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const sample = AnimeModel(
  id: 20,
  title: 'Naruto',
  imageUrl: '',
  score: 8.0,
  episodes: 220,
  synopsis: 'Ninja story',
  status: 'Finished Airing',
  genres: ['Action'],
  type: 'TV',
  year: 2002,
);

class FeatureFakeService extends AnimeService {
  FeatureFakeService() : super(requestInterval: Duration.zero);

  @override
  Future<AnimePage> fetchTopAnimePage({int page = 1}) =>
      fetchAnimePage(page: page);

  @override
  Future<AnimePage> fetchAnimePage({
    String query = '',
    int page = 1,
    AnimeFilter filter = const AnimeFilter(),
  }) async => const AnimePage(items: [sample], hasNextPage: false, page: 1);
}

void main() {
  testWidgets('favorite action persists from an anime card', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final store = AppStore();
    await store.initialize();

    await tester.pumpWidget(
      MaterialApp(
        home: HomePage(service: FeatureFakeService(), store: store),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Tambahkan ke favorit'));
    await tester.pumpAndSettle();

    expect(store.isFavorite(sample.id), isTrue);
    expect(find.byTooltip('Hapus dari favorit'), findsOneWidget);
  });
}
