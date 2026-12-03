import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/anime_filter.dart';
import '../models/anime_model.dart';

/// One page returned by [AnimeService.fetchAnimePage].
class AnimePage {
  const AnimePage({
    required this.items,
    required this.hasNextPage,
    required this.page,
  });

  final List<AnimeModel> items;
  final bool hasNextPage;
  final int page;
}

class AnimeException implements Exception {
  final String message;
  const AnimeException(this.message);
  @override
  String toString() => message;
}

class AnimeService {
  AnimeService({http.Client? client, Duration? requestInterval})
    : _client = client ?? http.Client(),
      _ownsClient = client == null,
      _requestInterval = requestInterval ?? const Duration(milliseconds: 400);

  final http.Client _client;
  final bool _ownsClient;

  /// Closes this service's client when it created the client itself.
  void close() {
    if (_ownsClient) _client.close();
  }

  final Duration _requestInterval;
  DateTime? _lastRequest;
  Future<void> _requestQueue = Future<void>.value();
  static const _baseUrl = 'https://api.tenrai.org/v1';

  Future<void> _waitForRequestSlot() {
    final next = _requestQueue.then((_) async {
      final previous = _lastRequest;
      if (previous != null) {
        final remaining =
            _requestInterval - DateTime.now().difference(previous);
        if (remaining > Duration.zero) await Future<void>.delayed(remaining);
      }
      _lastRequest = DateTime.now();
    });
    _requestQueue = next.catchError((Object _) {});
    return next;
  }

  Future<http.Response> _get(Uri uri) async {
    try {
      await _waitForRequestSlot();
      final response = await _client
          .get(uri)
          .timeout(const Duration(seconds: 20));
      if (response.statusCode < 200 || response.statusCode >= 300) {
        final message = response.statusCode == 429
            ? 'Terlalu banyak permintaan ke server. Tunggu sebentar, lalu coba lagi.'
            : 'Server mengembalikan kesalahan (HTTP ${response.statusCode}).';
        throw AnimeException(message);
      }
      return response;
    } on AnimeException {
      rethrow;
    } on TimeoutException {
      throw const AnimeException(
        'Permintaan terlalu lama. Periksa koneksi internet Anda.',
      );
    } on http.ClientException {
      throw const AnimeException(
        'Tidak dapat terhubung ke server. Periksa koneksi internet Anda.',
      );
    } catch (_) {
      throw const AnimeException(
        'Terjadi kesalahan saat mengambil data anime.',
      );
    }
  }

  Future<List<AnimeModel>> _fetchList(Uri uri) async {
    final response = await _get(uri);
    try {
      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      final data = decoded['data'] as List<dynamic>?;
      if (data == null) {
        throw const AnimeException('Format data dari server tidak sesuai.');
      }
      return data
          .map((item) => AnimeModel.fromJson(item as Map<String, dynamic>))
          .toList();
    } on AnimeException {
      rethrow;
    } catch (_) {
      throw const AnimeException('Data dari server tidak dapat dibaca.');
    }
  }

  /// Fetches one catalogue page (page numbers start at 1, 25 items per page).
  ///
  /// [filter] contributes Tenrai/Jikan-compatible query parameters. The
  /// returned [AnimePage.hasNextPage] reflects the provider pagination field.
  Future<AnimePage> fetchAnimePage({
    String query = '',
    int page = 1,
    AnimeFilter filter = const AnimeFilter(),
  }) async {
    if (page < 1 || page > 20000) {
      throw const AnimeException('Nomor halaman harus antara 1 dan 20000.');
    }
    final parameters = <String, String>{
      ...filter.toQueryParameters(),
      'page': '$page',
      'limit': '25',
    };
    final trimmedQuery = query.trim();
    if (trimmedQuery.isNotEmpty) parameters['q'] = trimmedQuery;
    return _fetchPage(
      Uri.parse('$_baseUrl/anime').replace(queryParameters: parameters),
      page,
    );
  }

  /// Ranked anime with provider pagination, rather than catalogue ID order.
  Future<AnimePage> fetchTopAnimePage({int page = 1}) {
    if (page < 1 || page > 20000) {
      throw const AnimeException('Nomor halaman harus antara 1 dan 20000.');
    }
    return _fetchPage(
      Uri.parse('$_baseUrl/top/anime')
          .replace(queryParameters: {'page': '$page', 'limit': '25'}),
      page,
    );
  }

  Future<AnimePage> _fetchPage(Uri uri, int page) async {
    final response = await _get(uri);
    try {
      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      final data = decoded['data'] as List<dynamic>?;
      if (data == null) {
        throw const AnimeException('Format data dari server tidak sesuai.');
      }
      final paginationValue = decoded['pagination'];
      if (paginationValue != null && paginationValue is! Map<String, dynamic>) {
        throw const AnimeException(
          'Format pagination dari server tidak sesuai.',
        );
      }
      final pagination = paginationValue as Map<String, dynamic>?;
      final nextPageValue = pagination?['has_next_page'];
      if (nextPageValue != null && nextPageValue is! bool) {
        throw const AnimeException(
          'Format pagination dari server tidak sesuai.',
        );
      }
      return AnimePage(
        items: data.map((item) {
          if (item is! Map<String, dynamic>) {
            throw const AnimeException('Format data anime tidak sesuai.');
          }
          return AnimeModel.fromJson(item);
        }).toList(),
        hasNextPage: nextPageValue == true,
        page: page,
      );
    } on AnimeException {
      rethrow;
    } catch (_) {
      throw const AnimeException('Data dari server tidak dapat dibaca.');
    }
  }

  /// Fetches anime recommended for fans of the anime with [id].
  ///
  /// Tenrai returns `{data: [{entry: <anime>, votes: n}]}`; recommendation
  /// records are unwrapped into the existing [AnimeModel] type.
  Future<List<AnimeModel>> fetchRecommendations(int id) async {
    if (id < 1) {
      throw const AnimeException('ID anime tidak valid.');
    }
    final response = await _get(
      Uri.parse('$_baseUrl/anime/$id/recommendations'),
    );
    try {
      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      final data = decoded['data'] as List<dynamic>?;
      if (data == null) {
        throw const AnimeException('Format data dari server tidak sesuai.');
      }
      return data.map((item) {
        final recommendation = item as Map<String, dynamic>;
        final entry = recommendation['entry'];
        if (entry is! Map<String, dynamic>) {
          throw const AnimeException('Format rekomendasi anime tidak sesuai.');
        }
        return AnimeModel.fromJson(entry);
      }).toList();
    } on AnimeException {
      rethrow;
    } catch (_) {
      throw const AnimeException('Data rekomendasi tidak dapat dibaca.');
    }
  }

  Future<List<AnimeModel>> fetchTopAnime() =>
      _fetchList(Uri.parse('$_baseUrl/top/anime?limit=24'));

  Future<List<AnimeModel>> searchAnime(String query) {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return fetchTopAnime();
    final uri = Uri.parse('$_baseUrl/anime')
        .replace(queryParameters: {'q': trimmed, 'limit': '24'});
    return _fetchList(uri);
  }

  Future<AnimeModel> fetchAnimeDetail(int id) async {
    final response = await _get(Uri.parse('$_baseUrl/anime/$id'));
    try {
      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      final data = decoded['data'] as Map<String, dynamic>?;
      if (data == null) {
        throw const AnimeException('Detail anime tidak ditemukan.');
      }
      return AnimeModel.fromJson(data);
    } on AnimeException {
      rethrow;
    } catch (_) {
      throw const AnimeException('Data detail dari server tidak dapat dibaca.');
    }
  }
}
