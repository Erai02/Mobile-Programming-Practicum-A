class AnimeModel {
  final int id;
  final String title;
  final String imageUrl;
  final double score;
  final int? episodes;
  final String synopsis;
  final String status;
  final List<String> genres;
  final String type;
  final int? year;

  /// Extended catalogue metadata. Fields are nullable when a list or
  /// recommendation response does not include the corresponding detail.
  final String? url;
  final String? titleEnglish;
  final String? titleJapanese;
  final List<String> titleSynonyms;
  final String largeImageUrl;
  final String? source;
  final String? duration;
  final String? rating;
  final int? rank;
  final int? popularity;
  final int? members;
  final int? favorites;
  final int? scoredBy;
  final DateTime? airedFrom;
  final DateTime? airedTo;
  final List<String> studios;
  final List<String> producers;
  final String? season;
  final String? trailerUrl;

  const AnimeModel({
    required this.id,
    required this.title,
    required this.imageUrl,
    required this.score,
    required this.episodes,
    required this.synopsis,
    required this.status,
    required this.genres,
    required this.type,
    required this.year,
    this.url,
    this.titleEnglish,
    this.titleJapanese,
    this.titleSynonyms = const [],
    this.largeImageUrl = '',
    this.source,
    this.duration,
    this.rating,
    this.rank,
    this.popularity,
    this.members,
    this.favorites,
    this.scoredBy,
    this.airedFrom,
    this.airedTo,
    this.studios = const [],
    this.producers = const [],
    this.season,
    this.trailerUrl,
  });

  factory AnimeModel.fromJson(Map<String, dynamic> json) {
    final images = _asMap(json['images']);
    final jpg = _asMap(images?['jpg']);
    final aired = _asMap(json['aired']);
    final trailer = _asMap(json['trailer']);
    final imageUrl = _asString(jpg?['image_url']) ?? '';

    return AnimeModel(
      id: _asInt(json['mal_id']) ?? 0,
      title: _asString(json['title']) ?? 'Judul tidak tersedia',
      imageUrl: imageUrl,
      score: _asDouble(json['score']) ?? 0,
      episodes: _asInt(json['episodes']),
      synopsis: _asString(json['synopsis']) ?? 'Sinopsis belum tersedia.',
      status: _asString(json['status']) ?? 'Status tidak tersedia',
      genres: _names(json['genres']),
      type: _asString(json['type']) ?? 'Tipe tidak tersedia',
      year: _asInt(json['year']),
      url: _asString(json['url']),
      titleEnglish: _asString(json['title_english']),
      titleJapanese: _asString(json['title_japanese']),
      titleSynonyms: _strings(json['title_synonyms']),
      largeImageUrl: _asString(jpg?['large_image_url']) ?? imageUrl,
      source: _asString(json['source']),
      duration: _asString(json['duration']),
      rating: _asString(json['rating']),
      rank: _asInt(json['rank']),
      popularity: _asInt(json['popularity']),
      members: _asInt(json['members']),
      favorites: _asInt(json['favorites']),
      scoredBy: _asInt(json['scored_by']),
      airedFrom: _asDateTime(aired?['from']),
      airedTo: _asDateTime(aired?['to']),
      studios: _names(json['studios']),
      producers: _names(json['producers']),
      season: _asString(json['season']),
      trailerUrl: _asString(trailer?['url']),
    );
  }

  Map<String, dynamic> toJson() => {
    'mal_id': id,
    'title': title,
    'images': {
      'jpg': {
        'image_url': imageUrl,
        if (largeImageUrl.isNotEmpty) 'large_image_url': largeImageUrl,
      },
    },
    'score': score,
    'episodes': episodes,
    'synopsis': synopsis,
    'status': status,
    'genres': genres.map((name) => {'name': name}).toList(),
    'type': type,
    'year': year,
    if (url != null) 'url': url,
    if (titleEnglish != null) 'title_english': titleEnglish,
    if (titleJapanese != null) 'title_japanese': titleJapanese,
    'title_synonyms': titleSynonyms,
    if (source != null) 'source': source,
    if (duration != null) 'duration': duration,
    if (rating != null) 'rating': rating,
    if (rank != null) 'rank': rank,
    if (popularity != null) 'popularity': popularity,
    if (members != null) 'members': members,
    if (favorites != null) 'favorites': favorites,
    if (scoredBy != null) 'scored_by': scoredBy,
    'aired': {
      if (airedFrom != null) 'from': airedFrom!.toIso8601String(),
      if (airedTo != null) 'to': airedTo!.toIso8601String(),
    },
    'studios': studios.map((name) => {'name': name}).toList(),
    'producers': producers.map((name) => {'name': name}).toList(),
    if (season != null) 'season': season,
    if (trailerUrl != null) 'trailer': {'url': trailerUrl},
  };

  static Map<String, dynamic>? _asMap(Object? value) {
    if (value is Map<String, dynamic>) return value;
    if (value is Map) return Map<String, dynamic>.from(value);
    return null;
  }

  static String? _asString(Object? value) => value is String ? value : null;

  static int? _asInt(Object? value) => value is num ? value.toInt() : null;

  static double? _asDouble(Object? value) =>
      value is num ? value.toDouble() : null;

  static DateTime? _asDateTime(Object? value) {
    final string = _asString(value);
    return string == null ? null : DateTime.tryParse(string);
  }

  static List<String> _strings(Object? value) {
    if (value is! List) return const [];
    return value.whereType<String>().toList(growable: false);
  }

  static List<String> _names(Object? value) {
    if (value is! List) return const [];
    return value
        .map(_asMap)
        .map((item) => _asString(item?['name']))
        .whereType<String>()
        .toList(growable: false);
  }
}
