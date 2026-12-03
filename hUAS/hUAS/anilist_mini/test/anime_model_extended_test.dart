import 'package:anilist_mini/models/anime_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('malformed optional metadata does not break a valid anime', () {
    final anime = AnimeModel.fromJson({
      'mal_id': 1,
      'title': 'Anime',
      'rank': 'unavailable',
      'popularity': false,
      'members': {},
      'favorites': [],
      'scored_by': 'not a count',
      'aired': {'from': 'not a date', 'to': 10},
      'studios': [
        null,
        'invalid',
        {'name': 123},
        {'name': 'Studio'},
      ],
      'producers': false,
      'title_synonyms': [null, 1, 'Alias'],
      'trailer': [],
    });
    expect(anime.id, 1);
    expect(anime.rank, isNull);
    expect(anime.popularity, isNull);
    expect(anime.members, isNull);
    expect(anime.favorites, isNull);
    expect(anime.scoredBy, isNull);
    expect(anime.airedFrom, isNull);
    expect(anime.airedTo, isNull);
    expect(anime.studios, ['Studio']);
    expect(anime.producers, isEmpty);
    expect(anime.titleSynonyms, ['Alias']);
    expect(anime.trailerUrl, isNull);
  });

  test('parses extended Jikan-compatible anime metadata safely', () {
    final anime = AnimeModel.fromJson({
      'mal_id': 5114,
      'url': 'https://myanimelist.net/anime/5114',
      'title': 'Fullmetal Alchemist: Brotherhood',
      'title_english': 'Fullmetal Alchemist: Brotherhood',
      'title_japanese': '鋼の錬金術師 FULLMETAL ALCHEMIST',
      'title_synonyms': ['FMA:B'],
      'images': {
        'jpg': {
          'image_url': 'https://example.com/poster.jpg',
          'large_image_url': 'https://example.com/poster-large.jpg',
        },
      },
      'source': 'Manga',
      'duration': '24 min per ep',
      'rating': 'R - 17+',
      'rank': 1,
      'popularity': 3,
      'members': 4000000,
      'favorites': 200000,
      'scored_by': 2355379,
      'season': 'spring',
      'trailer': {'url': 'https://youtube.com/watch?v=abc'},
      'aired': {
        'from': '2009-04-05T00:00:00+00:00',
        'to': '2010-07-04T00:00:00+00:00',
      },
      'studios': [
        {'name': 'Bones'},
      ],
      'producers': [
        {'name': 'Aniplex'},
      ],
    });

    expect(anime.url, 'https://myanimelist.net/anime/5114');
    expect(anime.titleEnglish, 'Fullmetal Alchemist: Brotherhood');
    expect(anime.titleJapanese, '鋼の錬金術師 FULLMETAL ALCHEMIST');
    expect(anime.titleSynonyms, ['FMA:B']);
    expect(anime.largeImageUrl, 'https://example.com/poster-large.jpg');
    expect(anime.source, 'Manga');
    expect(anime.duration, '24 min per ep');
    expect(anime.rating, 'R - 17+');
    expect(anime.rank, 1);
    expect(anime.popularity, 3);
    expect(anime.members, 4000000);
    expect(anime.favorites, 200000);
    expect(anime.scoredBy, 2355379);
    expect(anime.airedFrom, DateTime.parse('2009-04-05T00:00:00+00:00'));
    expect(anime.airedTo, DateTime.parse('2010-07-04T00:00:00+00:00'));
    expect(anime.studios, ['Bones']);
    expect(anime.producers, ['Aniplex']);
    expect(anime.season, 'spring');
    expect(anime.trailerUrl, 'https://youtube.com/watch?v=abc');
    final restored = AnimeModel.fromJson(anime.toJson());
    expect(restored.id, anime.id);
    expect(restored.title, anime.title);
    expect(restored.studios, anime.studios);
    expect(restored.producers, anime.producers);
    expect(restored.airedFrom, anime.airedFrom);
    expect(restored.scoredBy, anime.scoredBy);
    expect(restored.trailerUrl, anime.trailerUrl);
  });

  test(
    'falls back to the default title and image for recommendation entries',
    () {
      final anime = AnimeModel.fromJson({
        'mal_id': 1,
        'images': {
          'jpg': {'image_url': 'https://example.com/only-image.jpg'},
        },
      });

      expect(anime.title, 'Judul tidak tersedia');
      expect(anime.largeImageUrl, 'https://example.com/only-image.jpg');
      expect(anime.titleSynonyms, isEmpty);
      expect(anime.studios, isEmpty);
      expect(anime.airedFrom, isNull);
      expect(anime.airedTo, isNull);
    },
  );
}
