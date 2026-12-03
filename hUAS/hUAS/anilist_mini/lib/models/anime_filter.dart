/// Server-side anime sort keys supported by the Jikan-compatible API.
enum AnimeOrderBy {
  malId,
  title,
  titleEnglish,
  titleJapanese,
  startDate,
  endDate,
  episodes,
  score,
  rank,
  popularity,
  members,
  favorites,
}

/// Immutable search criteria for the Jikan-compatible Tenrai API.
class AnimeFilter {
  const AnimeFilter({
    this.type,
    this.status,
    this.genre,
    this.year,
    this.orderBy,
    this.descending = true,
  });

  /// Tenrai type (e.g. TV, Movie, OVA).
  final String? type;

  /// Tenrai/MAL status label (e.g. Finished Airing).
  final String? status;

  /// Anime genre name from `/v1/genres/anime`, or its numeric MAL ID.
  final String? genre;

  /// Restricts both aired start and end to the chosen calendar year.
  /// Consequently ongoing shows with no end date are not returned.
  final int? year;
  final AnimeOrderBy? orderBy;
  final bool descending;

  Map<String, String> toQueryParameters() => {
    if (type != null) 'type': _typeValue(type!),
    if (status != null) 'status': _statusValue(status!),
    if (genre != null) 'genres': _genreValue(genre!),
    if (year != null) ...{
      'start_date': '$year-01-01',
      'end_date': '$year-12-31',
    },
    if (orderBy != null) ...{
      'order_by': _orderValue(orderBy!),
      'sort': descending ? 'desc' : 'asc',
    },
  };

  static String _typeValue(String value) {
    final normalized = value.trim().toLowerCase().replaceAll('-', '_');
    const aliases = {'tv special': 'tv_special', 'tv_special': 'tv_special'};
    return aliases[normalized] ?? normalized;
  }

  static String _statusValue(String value) {
    switch (value.trim().toLowerCase()) {
      case 'finished airing':
      case 'complete':
        return 'complete';
      case 'currently airing':
      case 'airing':
        return 'airing';
      case 'not yet aired':
      case 'upcoming':
        return 'upcoming';
      default:
        return value.trim().toLowerCase();
    }
  }

  static String _genreValue(String value) {
    final normalized = value.trim().toLowerCase();
    const genreIds = {
      'action': '1',
      'adventure': '2',
      'avant garde': '5',
      'award winning': '46',
      'boys love': '28',
      'comedy': '4',
      'drama': '8',
      'ecchi': '9',
      'fantasy': '10',
      'girls love': '26',
      'gourmet': '47',
      'horror': '14',
      'mystery': '7',
      'romance': '22',
      'sci-fi': '24',
      'science fiction': '24',
      'slice of life': '36',
      'sports': '30',
      'supernatural': '37',
      'suspense': '41',
      'thriller': '41',
      'erotica': '49',
      'hentai': '12',
      'adult cast': '50',
      'anthropomorphic': '51',
      'cgdct': '52',
      'childcare': '53',
      'combat sports': '54',
      'crossdressing': '81',
      'delinquents': '55',
      'detective': '39',
      'educational': '56',
      'gag humor': '57',
      'gore': '58',
      'harem': '35',
      'high stakes game': '59',
      'historical': '13',
      'idols (female)': '60',
      'idols (male)': '61',
      'isekai': '62',
      'iyashikei': '63',
      'love polygon': '64',
      'love status quo': '74',
      'magical sex shift': '65',
      'mahou shoujo': '66',
      'martial arts': '17',
      'mecha': '18',
      'medical': '67',
      'military': '38',
      'music': '19',
      'mythology': '6',
      'organized crime': '68',
      'otaku culture': '69',
      'parody': '20',
      'performing arts': '70',
      'pets': '71',
      'psychological': '40',
      'racing': '3',
      'reincarnation': '72',
      'reverse harem': '73',
      'samurai': '21',
      'school': '23',
      'showbiz': '75',
      'space': '29',
      'strategy game': '11',
      'super power': '31',
      'survival': '76',
      'team sports': '77',
      'time travel': '78',
      'urban fantasy': '82',
      'vampire': '32',
      'video game': '79',
      'villainess': '83',
      'visual arts': '80',
      'workplace': '48',
      'josei': '43',
      'kids': '15',
      'seinen': '42',
      'shoujo': '25',
      'shounen': '27',
    };
    final numeric = int.tryParse(normalized);
    if (numeric != null && numeric > 0) return '$numeric';
    final id = genreIds[normalized];
    if (id == null) {
      throw ArgumentError.value(value, 'genre', 'Unknown anime genre');
    }
    return id;
  }

  static String _orderValue(AnimeOrderBy value) {
    const values = {
      AnimeOrderBy.malId: 'mal_id',
      AnimeOrderBy.title: 'title',
      AnimeOrderBy.titleEnglish: 'title_english',
      AnimeOrderBy.titleJapanese: 'title_japanese',
      AnimeOrderBy.startDate: 'start_date',
      AnimeOrderBy.endDate: 'end_date',
      AnimeOrderBy.episodes: 'episodes',
      AnimeOrderBy.score: 'score',
      AnimeOrderBy.rank: 'rank',
      AnimeOrderBy.popularity: 'popularity',
      AnimeOrderBy.members: 'members',
      AnimeOrderBy.favorites: 'favorites',
    };
    return values[value]!;
  }
}
