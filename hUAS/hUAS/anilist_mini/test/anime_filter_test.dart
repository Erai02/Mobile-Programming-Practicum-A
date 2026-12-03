import 'package:anilist_mini/models/anime_filter.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('filter produces request parameters and filters/sorts locally', () {
    const filter = AnimeFilter(
      type: 'TV',
      status: 'Finished Airing',
      genre: 'Action',
      year: 2020,
      orderBy: AnimeOrderBy.score,
      descending: true,
    );

    expect(filter.toQueryParameters(), {
      'type': 'tv',
      'status': 'complete',
      'genres': '1',
      'start_date': '2020-01-01',
      'end_date': '2020-12-31',
      'order_by': 'score',
      'sort': 'desc',
    });
  });

  test('maps provider type, status, genre and sort aliases', () {
    const filter = AnimeFilter(
      type: 'TV Special',
      status: 'Currently Airing',
      genre: 'Comedy',
      orderBy: AnimeOrderBy.startDate,
      descending: false,
    );
    expect(filter.toQueryParameters(), {
      'type': 'tv_special',
      'status': 'airing',
      'genres': '4',
      'order_by': 'start_date',
      'sort': 'asc',
    });
    expect(const AnimeFilter(status: 'Not yet aired').toQueryParameters(), {
      'status': 'upcoming',
    });
    expect(const AnimeFilter(genre: '24').toQueryParameters(), {
      'genres': '24',
    });
  });

  test('unknown genre names are rejected instead of silently ignored', () {
    expect(
      () => const AnimeFilter(genre: 'not a genre').toQueryParameters(),
      throwsArgumentError,
    );
  });
}
