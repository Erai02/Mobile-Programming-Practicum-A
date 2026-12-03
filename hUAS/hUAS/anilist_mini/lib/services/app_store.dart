import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The user's local watchlist state. An entry can also retain the original API
/// JSON so it can be displayed without a network request.
enum WatchlistStatus { planToWatch, watching, completed, onHold, dropped }

class WatchlistEntry {
  const WatchlistEntry({
    required this.status,
    required this.progress,
    this.animeJson,
  });

  final WatchlistStatus status;
  final int progress;
  final Map<String, dynamic>? animeJson;
}

class CachedApiResponse {
  const CachedApiResponse({required this.json, required this.cachedAt});

  /// The complete JSON response, including pagination and any metadata.
  final Map<String, dynamic> json;
  final DateTime cachedAt;
}

/// Persistent local app state. Call [initialize] before reading state; writes
/// also initialize lazily. Storage failures leave the in-memory state usable.
/// API cache keys are supplied by the caller and must uniquely describe the
/// endpoint, query and filters (for example `search:q=naruto&type=tv`).
class AppStore extends ChangeNotifier {
  AppStore({Future<SharedPreferences> Function()? preferencesLoader})
    : _preferencesLoader = preferencesLoader ?? SharedPreferences.getInstance;

  static const _favoritesKey = 'app_store.favorites.v1';
  static const _themeKey = 'app_store.theme.v1';
  static const _historyKey = 'app_store.search_history.v1';
  static const _watchlistKey = 'app_store.watchlist.v1';
  static const _cacheKey = 'app_store.api_cache.v1';
  static const maxSearchHistory = 20;

  final Future<SharedPreferences> Function() _preferencesLoader;
  SharedPreferences? _preferences;
  Future<void>? _initialization;
  Future<void> _writes = Future<void>.value();
  final Map<int, Map<String, dynamic>> _favorites = {};
  final List<String> _history = [];
  final Map<int, WatchlistEntry> _watchlist = {};
  final Map<String, CachedApiResponse> _cache = {};
  ThemeMode _themeMode = ThemeMode.system;
  bool _disposed = false;

  void _notifyListeners() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  Future<void> initialize() => _initialization ??= _load();

  Future<void> _load() async {
    try {
      _preferences = await _preferencesLoader();
    } catch (_) {
      // No disk access: keep defaults and permit normal in-memory writes.
      _notifyListeners();
      return;
    }
    try {
      final decoded = jsonDecode(
        _preferences!.getString(_favoritesKey) ?? '{}',
      );
      if (decoded is Map) {
        for (final entry in decoded.entries) {
          final id = int.tryParse(entry.key.toString());
          if (id != null && entry.value is Map<String, dynamic>) {
            _favorites[id] = _copyJson(entry.value as Map<String, dynamic>);
          }
        }
      }
    } catch (_) {
      // Corrupt favorites must not prevent loading independent state.
    }
    try {
      _themeMode = ThemeMode.values.byName(
        _preferences!.getString(_themeKey) ?? ThemeMode.system.name,
      );
    } catch (_) {
      _themeMode = ThemeMode.system;
    }
    try {
      final decoded = jsonDecode(_preferences!.getString(_historyKey) ?? '[]');
      if (decoded is List) {
        _history.addAll(decoded.whereType<String>().take(maxSearchHistory));
      }
    } catch (_) {
      // Ignore corrupt search history only.
    }
    try {
      final decoded = jsonDecode(
        _preferences!.getString(_watchlistKey) ?? '{}',
      );
      if (decoded is Map) {
        for (final item in decoded.entries) {
          try {
            final id = int.parse(item.key.toString());
            final value = item.value as Map<String, dynamic>;
            final status = WatchlistStatus.values.byName(
              value['status'] as String,
            );
            final progress = value['progress'] as int;
            if (progress < 0) continue;
            final raw = value['animeJson'];
            _watchlist[id] = WatchlistEntry(
              status: status,
              progress: progress,
              animeJson: raw is Map<String, dynamic> ? _copyJson(raw) : null,
            );
          } catch (_) {
            // Skip one malformed entry, not the entire watchlist.
          }
        }
      }
    } catch (_) {
      // Ignore corrupt watchlist only.
    }
    try {
      final decoded = jsonDecode(_preferences!.getString(_cacheKey) ?? '{}');
      if (decoded is Map) {
        for (final item in decoded.entries) {
          try {
            final value = item.value as Map<String, dynamic>;
            final json = value['json'] as Map<String, dynamic>;
            final timestamp = DateTime.parse(value['cachedAt'] as String);
            _cache[item.key as String] = CachedApiResponse(
              json: _copyJson(json),
              cachedAt: timestamp,
            );
          } catch (_) {
            // Skip one invalid cache entry, not the entire cache.
          }
        }
      }
    } catch (_) {
      // Ignore corrupt cache only.
    }
    _notifyListeners();
  }

  // JSON round-trip provides a deep copy, preventing a caller from mutating
  // cached/favorite/watchlist data behind ChangeNotifier's back.
  static Map<String, dynamic> _copyJson(Map<String, dynamic> value) =>
      jsonDecode(jsonEncode(value)) as Map<String, dynamic>;

  Future<void> _save(String key, String value) async {
    // Serialize writes to avoid a slower earlier write replacing newer state.
    _writes = _writes.then((_) async {
      try {
        await _preferences?.setString(key, value);
      } catch (_) {
        // Preferences can fail on restricted/read-only storage. State remains
        // valid for this process; persistence is best-effort.
      }
    });
    await _writes;
  }

  ThemeMode get themeMode => _themeMode;
  Set<int> get favorites => Set<int>.unmodifiable(_favorites.keys);
  bool isFavorite(int id) => _favorites.containsKey(id);
  Map<int, Map<String, dynamic>> get favoriteAnimeJson =>
      Map<int, Map<String, dynamic>>.unmodifiable(
        _favorites.map((id, json) => MapEntry(id, _copyJson(json))),
      );
  List<String> get searchHistory => List<String>.unmodifiable(_history);
  Map<int, WatchlistEntry> get watchlistEntries =>
      Map<int, WatchlistEntry>.unmodifiable(
        _watchlist.map(
          (id, entry) => MapEntry(
            id,
            WatchlistEntry(
              status: entry.status,
              progress: entry.progress,
              animeJson: entry.animeJson == null
                  ? null
                  : _copyJson(entry.animeJson!),
            ),
          ),
        ),
      );

  Future<void> setThemeMode(ThemeMode mode) async {
    await initialize();
    _themeMode = mode;
    _notifyListeners();
    await _save(_themeKey, mode.name);
  }

  Future<void> setFavorite(
    int id,
    bool favorite, {
    Map<String, dynamic>? animeJson,
  }) async {
    await initialize();
    if (favorite) {
      _favorites[id] = animeJson == null
          ? (_favorites[id] ?? <String, dynamic>{})
          : _copyJson(animeJson);
    } else {
      _favorites.remove(id);
    }
    _notifyListeners();
    await _save(
      _favoritesKey,
      jsonEncode(_favorites.map((id, value) => MapEntry('$id', value))),
    );
  }

  Future<bool> toggleFavorite(int id, {Map<String, dynamic>? animeJson}) async {
    await initialize();
    final favorite = !isFavorite(id);
    await setFavorite(id, favorite, animeJson: animeJson);
    return favorite;
  }

  Future<void> addSearchQuery(String query) async {
    await initialize();
    final trimmed = query.trim();
    if (trimmed.isEmpty) return;
    _history.removeWhere((item) => item.toLowerCase() == trimmed.toLowerCase());
    _history.insert(0, trimmed);
    if (_history.length > maxSearchHistory) {
      _history.removeRange(maxSearchHistory, _history.length);
    }
    _notifyListeners();
    await _save(_historyKey, jsonEncode(_history));
  }

  Future<void> removeSearchQuery(String query) async {
    await initialize();
    _history.removeWhere(
      (item) => item.toLowerCase() == query.trim().toLowerCase(),
    );
    _notifyListeners();
    await _save(_historyKey, jsonEncode(_history));
  }

  Future<void> clearSearchHistory() async {
    await initialize();
    _history.clear();
    _notifyListeners();
    await _save(_historyKey, '[]');
  }

  Future<void> setWatchlistStatus(
    int id,
    WatchlistStatus? status, {
    Map<String, dynamic>? animeJson,
  }) async {
    await initialize();
    if (status == null) {
      _watchlist.remove(id);
    } else {
      final existing = _watchlist[id];
      _watchlist[id] = WatchlistEntry(
        status: status,
        progress: existing?.progress ?? 0,
        animeJson: animeJson == null
            ? existing?.animeJson
            : _copyJson(animeJson),
      );
    }
    _notifyListeners();
    await _saveWatchlist();
  }

  Future<void> setWatchProgress(int id, int progress) async {
    if (progress < 0) throw ArgumentError.value(progress, 'progress');
    await initialize();
    final existing = _watchlist[id];
    _watchlist[id] = WatchlistEntry(
      status: existing?.status ?? WatchlistStatus.planToWatch,
      progress: progress,
      animeJson: existing?.animeJson,
    );
    _notifyListeners();
    await _saveWatchlist();
  }

  Future<void> removeWatchlistEntry(int id) => setWatchlistStatus(id, null);

  Future<void> _saveWatchlist() => _save(
    _watchlistKey,
    jsonEncode(
      _watchlist.map(
        (id, entry) => MapEntry('$id', {
          'status': entry.status.name,
          'progress': entry.progress,
          'animeJson': entry.animeJson,
        }),
      ),
    ),
  );

  /// Returns only the exact key's response; no fallback to another search.
  /// Optionally rejects stale data without removing it from disk.
  CachedApiResponse? getCachedApiResponse(String key, {Duration? maxAge}) {
    final value = _cache[key];
    if (value == null ||
        (maxAge != null &&
            DateTime.now().difference(value.cachedAt) > maxAge)) {
      return null;
    }
    return CachedApiResponse(
      json: _copyJson(value.json),
      cachedAt: value.cachedAt,
    );
  }

  Future<void> cacheApiResponse(
    String key,
    Map<String, dynamic> json, {
    DateTime? cachedAt,
  }) async {
    if (key.isEmpty) throw ArgumentError.value(key, 'key');
    await initialize();
    _cache[key] = CachedApiResponse(
      json: _copyJson(json),
      cachedAt: cachedAt ?? DateTime.now().toUtc(),
    );
    _notifyListeners();
    await _saveCache();
  }

  Future<void> removeCachedApiResponse(String key) async {
    await initialize();
    _cache.remove(key);
    _notifyListeners();
    await _saveCache();
  }

  Future<void> clearApiCache() async {
    await initialize();
    _cache.clear();
    _notifyListeners();
    await _saveCache();
  }

  Future<void> _saveCache() => _save(
    _cacheKey,
    jsonEncode(
      _cache.map(
        (key, entry) => MapEntry(key, {
          'json': entry.json,
          'cachedAt': entry.cachedAt.toIso8601String(),
        }),
      ),
    ),
  );
}
