import 'dart:convert';

import 'package:flutter/material.dart';

import '../main.dart';
import '../models/anime_model.dart';
import '../models/anime_filter.dart';
import '../services/anime_service.dart';
import '../services/app_store.dart';
import '../widgets/safe_anime_image.dart';
import 'detail_page.dart' show DetailPage;
import 'schedule_page.dart';
import 'library_page.dart';
import 'settings_page.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key, this.service, this.store});
  final AnimeService? service;
  final AppStore? store;
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late final AnimeService _service;
  late final AppStore _store;
  late final bool _ownsService;
  late final bool _ownsStore;
  late Future<List<AnimeModel>> _animeFuture;
  List<AnimeModel> _additionalAnime = [];
  final _searchController = TextEditingController();
  final _gridScrollController = ScrollController();
  String _sectionTitle = 'Top Anime';
  AnimeFilter _filter = const AnimeFilter(orderBy: AnimeOrderBy.score);
  int _page = 1;
  bool _hasNextPage = false;
  bool _loadingMore = false;
  DateTime? _cachedAt;
  String? _loadError;
  int _requestId = 0;
  String _activeQuery = '';

  bool _isTopAnimeRequest(String query, AnimeFilter filter) =>
      query.isEmpty &&
      filter.type == null &&
      filter.status == null &&
      filter.genre == null &&
      filter.year == null &&
      filter.orderBy == AnimeOrderBy.score &&
      filter.descending;

  String _cacheKey(String query, int page, AnimeFilter filter) => jsonEncode({
    'endpoint': _isTopAnimeRequest(query, filter) ? 'top/anime' : 'anime',
    'query': query,
    'page': page,
    'filter': filter.toQueryParameters(),
  });

  Future<AnimePage> _requestPage({
    required String query,
    required int page,
    required AnimeFilter filter,
  }) => _isTopAnimeRequest(query, filter)
      ? _service.fetchTopAnimePage(page: page)
      : _service.fetchAnimePage(query: query, page: page, filter: filter);

  Future<List<AnimeModel>> _fetchPage(
    int page, {
    required String query,
    required AnimeFilter filter,
    required int requestId,
  }) async {
    final key = _cacheKey(query, page, filter);
    try {
      final response = await _requestPage(
        query: query,
        page: page,
        filter: filter,
      );
      if (mounted && requestId == _requestId) {
        setState(() {
          _hasNextPage = response.hasNextPage;
          _cachedAt = null;
        });
      }
      await _store.cacheApiResponse(key, {
        'data': response.items.map((anime) => anime.toJson()).toList(),
        'hasNextPage': response.hasNextPage,
      });
      return response.items;
    } catch (_) {
      final cached = _store.getCachedApiResponse(
        key,
        maxAge: const Duration(days: 30),
      );
      final data = cached?.json['data'];
      if (data is! List) rethrow;
      if (mounted && requestId == _requestId) {
        setState(() {
          _hasNextPage = cached?.json['hasNextPage'] == true;
          _cachedAt = cached?.cachedAt;
        });
      }
      return data
          .whereType<Map>()
          .map((item) => AnimeModel.fromJson(Map<String, dynamic>.from(item)))
          .toList();
    }
  }

  void _startPage({String? queryOverride}) {
    if (_gridScrollController.hasClients) _gridScrollController.jumpTo(0);
    final requestId = ++_requestId;
    final query = _activeQuery = (queryOverride ?? _searchController.text)
        .trim();
    final filter = _filter;
    _page = 1;
    _additionalAnime = [];
    _hasNextPage = false;
    _cachedAt = null;
    _loadError = null;
    final future =
        _fetchPage(
          1,
          query: query,
          filter: filter,
          requestId: requestId,
        ).catchError((Object error) {
          if (mounted && requestId == _requestId) {
            setState(() => _loadError = '$error');
          }
          return <AnimeModel>[];
        });
    setState(() {
      _animeFuture = future;
    });
  }

  Future<void> _loadMore() async {
    if (_loadingMore || !_hasNextPage) return;
    final requestId = _requestId;
    final query = _activeQuery;
    final filter = _filter;
    setState(() => _loadingMore = true);
    try {
      final current = await _animeFuture;
      final nextPage = _page + 1;
      final next = await _fetchPage(
        nextPage,
        query: query,
        filter: filter,
        requestId: requestId,
      );
      if (!mounted || requestId != _requestId) return;
      final seen = current.map((anime) => anime.id).toSet();
      setState(() {
        _page = nextPage;
        // Keep the initial future and grid mounted while appending pages.
        _additionalAnime = [
          ..._additionalAnime,
          ...next,
        ].where((anime) => seen.add(anime.id)).toList();
      });
    } catch (error) {
      if (mounted && requestId == _requestId) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Halaman berikutnya gagal dimuat: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  String _dateLabel(DateTime value) {
    final local = value.toLocal();
    return '${local.day.toString().padLeft(2, '0')}/'
        '${local.month.toString().padLeft(2, '0')}/${local.year} '
        '${local.hour.toString().padLeft(2, '0')}:'
        '${local.minute.toString().padLeft(2, '0')}';
  }

  void _openDetail(AnimeModel anime) => Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) =>
          DetailPage(anime: anime, store: _store, service: _service),
    ),
  );

  Future<void> _openScheduleDetail(int id) async {
    try {
      final anime = await _service.fetchAnimeDetail(id);
      if (mounted) _openDetail(anime);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Detail gagal dibuka: $error')));
      }
    }
  }

  Future<void> _chooseFilter() async {
    final filter = await showModalBottomSheet<AnimeFilter>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _FilterSheet(filter: _filter),
    );
    if (filter == null || !mounted) return;
    _filter = filter;
    _sectionTitle = _searchController.text.trim().isEmpty
        ? 'Anime terfilter'
        : 'Hasil Pencarian: ${_searchController.text.trim()}';
    _startPage();
  }

  @override
  void initState() {
    super.initState();
    _ownsService = widget.service == null;
    _service = widget.service ?? AnimeService();
    _ownsStore = widget.store == null;
    _store = widget.store ?? AppStore();
    final requestId = ++_requestId;
    _animeFuture = _store.initialize().then(
      (_) => _fetchPage(1, query: '', filter: _filter, requestId: requestId),
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    _gridScrollController.dispose();
    if (_ownsService) _service.close();
    if (_ownsStore) _store.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    FocusScope.of(context).unfocus();
    final query = _searchController.text.trim();
    if (query.isNotEmpty) await _store.addSearchQuery(query);
    if (!mounted) return;
    setState(
      () => _sectionTitle = query.isEmpty
          ? 'Top Anime'
          : 'Hasil Pencarian: $query',
    );
    _startPage();
  }

  void _showTopAnime() {
    _searchController.clear();
    _filter = const AnimeFilter(orderBy: AnimeOrderBy.score);
    setState(() => _sectionTitle = 'Top Anime');
    _startPage();
  }

  void _retry() => _startPage(queryOverride: _activeQuery);

  void _scrollToTop() {
    if (!_gridScrollController.hasClients) return;
    final distance = _gridScrollController.offset;
    final duration = Duration(
      milliseconds: (distance / 3).round().clamp(700, 1400),
    );
    _gridScrollController.animateTo(
      0,
      duration: duration,
      curve: Curves.easeInOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _store,
      builder: (context, _) => Scaffold(
        floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
        floatingActionButton: AnimatedBuilder(
          animation: _gridScrollController,
          builder: (context, _) {
            if (!_gridScrollController.hasClients ||
                _gridScrollController.offset <= 300) {
              return const SizedBox.shrink();
            }
            return FloatingActionButton(
              tooltip: 'Kembali ke atas',
              onPressed: _scrollToTop,
              child: const Icon(Icons.arrow_upward),
            );
          },
        ),
        appBar: AppBar(
          title: const Text(
            'AniList Mini',
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          actions: [
            IconButton(
              tooltip: 'Favorit dan watchlist',
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => LibraryPage(store: _store, service: _service),
                ),
              ),
              icon: const Icon(Icons.bookmarks_outlined),
            ),
            IconButton(
              tooltip: 'Jadwal tayang',
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => SchedulePage(onAnimeTap: _openScheduleDetail),
                ),
              ),
              icon: const Icon(Icons.calendar_month_outlined),
            ),
            IconButton(
              tooltip: 'Pengaturan',
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => SettingsPage(store: _store)),
              ),
              icon: const Icon(Icons.settings_outlined),
            ),
            IconButton(
              onPressed: _retry,
              tooltip: 'Refresh anime populer',
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 900),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Temukan anime favoritmu',
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 5),
                    const Text(
                      'Jelajahi anime populer atau cari berdasarkan judul.',
                      style: TextStyle(color: appMuted),
                    ),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _searchController,
                            textInputAction: TextInputAction.search,
                            onSubmitted: (_) => _search(),
                            onChanged: (_) => setState(() {}),
                            decoration: InputDecoration(
                              hintText: 'Cari anime, misalnya Naruto...',
                              prefixIcon: const Icon(Icons.search),
                              suffixIcon: _searchController.text.isEmpty
                                  ? null
                                  : IconButton(
                                      tooltip: 'Hapus pencarian',
                                      onPressed: () =>
                                          setState(_searchController.clear),
                                      icon: const Icon(Icons.clear),
                                    ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        SizedBox(
                          height: 56,
                          child: FilledButton(
                            onPressed: _search,
                            child: const Text('Cari'),
                          ),
                        ),
                      ],
                    ),
                    if (_store.searchHistory.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      SizedBox(
                        height: 36,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: _store.searchHistory.take(6).length,
                          separatorBuilder: (_, _) => const SizedBox(width: 6),
                          itemBuilder: (context, index) {
                            final query = _store.searchHistory[index];
                            return ActionChip(
                              label: Text(query),
                              onPressed: () {
                                _searchController.text = query;
                                _search();
                              },
                            );
                          },
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            _sectionTitle,
                            style: Theme.of(context).textTheme.titleLarge
                                ?.copyWith(fontWeight: FontWeight.bold),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Filter anime',
                          onPressed: _chooseFilter,
                          icon: const Icon(Icons.tune),
                        ),
                        if (_sectionTitle != 'Top Anime')
                          TextButton(
                            onPressed: _showTopAnime,
                            child: const Text('Top Anime'),
                          ),
                      ],
                    ),
                    if (_cachedAt != null)
                      Text(
                        'Mode offline • cache ${_dateLabel(_cachedAt!)}',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.tertiary,
                        ),
                      ),
                    const SizedBox(height: 10),
                    Expanded(
                      child: FutureBuilder<List<AnimeModel>>(
                        future: _animeFuture,
                        builder: (context, snapshot) {
                          if (snapshot.connectionState ==
                              ConnectionState.waiting) {
                            return const Center(
                              child: CircularProgressIndicator(),
                            );
                          }
                          if (snapshot.hasError || _loadError != null) {
                            return _MessageState(
                              icon: Icons.cloud_off,
                              title: 'Data gagal dimuat',
                              message: _loadError ?? '${snapshot.error}',
                              buttonText: 'Coba Lagi',
                              onPressed: _retry,
                            );
                          }
                          final animeList = [
                            ...(snapshot.data ?? const <AnimeModel>[]),
                            ..._additionalAnime,
                          ];
                          if (animeList.isEmpty) {
                            return _MessageState(
                              icon: Icons.search_off,
                              title: 'Anime tidak ditemukan',
                              message:
                                  'Coba gunakan judul atau kata kunci lain.',
                              buttonText: 'Tampilkan Top Anime',
                              onPressed: _showTopAnime,
                            );
                          }
                          return LayoutBuilder(
                            builder: (context, constraints) {
                              final columns = constraints.maxWidth >= 760
                                  ? 4
                                  : constraints.maxWidth >= 520
                                  ? 3
                                  : 2;
                              return GridView.builder(
                                controller: _gridScrollController,
                                padding: const EdgeInsets.only(bottom: 96),
                                itemCount:
                                    animeList.length + (_hasNextPage ? 1 : 0),
                                gridDelegate:
                                    SliverGridDelegateWithFixedCrossAxisCount(
                                      crossAxisCount: columns,
                                      crossAxisSpacing: 13,
                                      mainAxisSpacing: 13,
                                      childAspectRatio: .59,
                                    ),
                                itemBuilder: (context, index) {
                                  if (index == animeList.length) {
                                    return Card(
                                      child: Center(
                                        child: _loadingMore
                                            ? const CircularProgressIndicator()
                                            : FilledButton(
                                                onPressed: _loadMore,
                                                child: const Text(
                                                  'Muat lebih banyak',
                                                ),
                                              ),
                                      ),
                                    );
                                  }
                                  final anime = animeList[index];
                                  return _AnimeCard(
                                    anime: anime,
                                    favorite: _store.isFavorite(anime.id),
                                    onFavorite: () => _store.toggleFavorite(
                                      anime.id,
                                      animeJson: anime.toJson(),
                                    ),
                                    onTap: () => _openDetail(anime),
                                  );
                                },
                              );
                            },
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FilterSheet extends StatefulWidget {
  const _FilterSheet({required this.filter});
  final AnimeFilter filter;
  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  final _formKey = GlobalKey<FormState>();
  late String? _type = widget.filter.type;
  late String? _status = widget.filter.status;
  late String? _genre = widget.filter.genre;
  late AnimeOrderBy? _order = widget.filter.orderBy;
  late bool _descending = widget.filter.descending;
  late String _year = widget.filter.year?.toString() ?? '';

  Widget _dropdown(
    String label,
    String? value,
    List<String> values,
    ValueChanged<String?> onChanged, {
    Key? key,
  }) => DropdownButtonFormField<String>(
    key: key,
    isExpanded: true,
    initialValue: value,
    decoration: InputDecoration(labelText: label),
    items: [
      const DropdownMenuItem(value: null, child: Text('Semua')),
      ...{
        ...values,
        ?value,
      }.map((item) => DropdownMenuItem(value: item, child: Text(item))),
    ],
    onChanged: onChanged,
  );

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        20,
        20,
        MediaQuery.viewInsetsOf(context).bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Filter dan pengurutan',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              _dropdown(
                'Tipe',
                _type,
                ['TV', 'Movie', 'OVA', 'ONA', 'Special', 'Music'],
                (value) => setState(() => _type = value),
                key: const Key('filter-type'),
              ),
              const SizedBox(height: 16),
              _dropdown('Status', _status, [
                'Finished Airing',
                'Currently Airing',
                'Not yet aired',
              ], (value) => setState(() => _status = value)),
              const SizedBox(height: 16),
              _dropdown('Genre', _genre, [
                'Action',
                'Adventure',
                'Comedy',
                'Drama',
                'Fantasy',
                'Romance',
                'Sci-Fi',
                'Horror',
                'Mystery',
              ], (value) => setState(() => _genre = value)),
              const SizedBox(height: 16),
              TextFormField(
                initialValue: _year,
                decoration: const InputDecoration(
                  labelText: 'Tahun tayang',
                  helperText: 'Awal dan akhir penayangan dalam tahun ini.',
                ),
                keyboardType: TextInputType.number,
                onChanged: (value) => _year = value,
                validator: (value) {
                  if (value == null || value.trim().isEmpty) return null;
                  final year = int.tryParse(value.trim());
                  return year == null || year < 1900 || year > 2200
                      ? 'Masukkan tahun antara 1900 dan 2200.'
                      : null;
                },
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<AnimeOrderBy>(
                isExpanded: true,
                initialValue: _order,
                decoration: const InputDecoration(labelText: 'Urutkan'),
                items: const [
                  DropdownMenuItem(value: null, child: Text('Default')),
                  DropdownMenuItem(
                    value: AnimeOrderBy.score,
                    child: Text('Rating'),
                  ),
                  DropdownMenuItem(
                    value: AnimeOrderBy.title,
                    child: Text('Judul'),
                  ),
                  DropdownMenuItem(
                    value: AnimeOrderBy.popularity,
                    child: Text('Popularitas'),
                  ),
                  DropdownMenuItem(
                    value: AnimeOrderBy.startDate,
                    child: Text('Tanggal rilis'),
                  ),
                ],
                onChanged: (value) => setState(() => _order = value),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Urutan menurun'),
                value: _descending,
                onChanged: (value) => setState(() => _descending = value),
              ),
              FilledButton(
                onPressed: () {
                  if (!_formKey.currentState!.validate()) return;
                  Navigator.pop(
                    context,
                    AnimeFilter(
                      type: _type,
                      status: _status,
                      genre: _genre,
                      year: int.tryParse(_year.trim()),
                      orderBy: _order,
                      descending: _descending,
                    ),
                  );
                },
                child: const Text('Terapkan filter'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _AnimeCard extends StatelessWidget {
  const _AnimeCard({
    required this.anime,
    required this.favorite,
    required this.onFavorite,
    required this.onTap,
  });
  final AnimeModel anime;
  final bool favorite;
  final Future<bool> Function() onFavorite;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Material(
    color: Theme.of(context).colorScheme.surfaceContainerHighest,
    borderRadius: BorderRadius.circular(16),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: [
                SafeAnimeImage(url: anime.imageUrl),
                Positioned(
                  right: 4,
                  top: 4,
                  child: Material(
                    color: Colors.black54,
                    shape: const CircleBorder(),
                    child: IconButton(
                      tooltip: favorite
                          ? 'Hapus dari favorit'
                          : 'Tambahkan ke favorit',
                      onPressed: onFavorite,
                      icon: Icon(
                        favorite ? Icons.favorite : Icons.favorite_border,
                        color: favorite ? Colors.pinkAccent : Colors.white,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(11, 10, 11, 4),
            child: Text(
              anime.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w600, height: 1.2),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(11, 3, 11, 11),
            child: Row(
              children: [
                const Icon(Icons.star, color: appGold, size: 17),
                const SizedBox(width: 4),
                Text(
                  anime.score == 0 ? '-' : anime.score.toStringAsFixed(1),
                  style: const TextStyle(
                    color: appGold,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    anime.type,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.end,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class _MessageState extends StatelessWidget {
  const _MessageState({
    required this.icon,
    required this.title,
    required this.message,
    required this.buttonText,
    required this.onPressed,
  });
  final IconData icon;
  final String title;
  final String message;
  final String buttonText;
  final VoidCallback onPressed;
  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: appLavender, size: 56),
          const SizedBox(height: 14),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(color: appMuted),
          ),
          const SizedBox(height: 18),
          FilledButton.icon(
            onPressed: onPressed,
            icon: const Icon(Icons.refresh),
            label: Text(buttonText),
          ),
        ],
      ),
    ),
  );
}
