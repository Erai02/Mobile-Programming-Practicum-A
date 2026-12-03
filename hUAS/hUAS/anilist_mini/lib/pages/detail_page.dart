import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/anime_model.dart';
import '../services/anime_service.dart';
import '../services/app_store.dart';
import '../services/reminder_service.dart';
import '../widgets/safe_anime_image.dart';

const appSurface = Color(0xFF1C1B2B);
const appLavender = Color(0xFFB39BFF);
const appMuted = Color(0xFFA9A5BC);
const appGold = Color(0xFFF8C95C);

class DetailPage extends StatefulWidget {
  const DetailPage({
    super.key,
    required this.anime,
    this.store,
    this.service,
    this.reminderService,
  });
  final AnimeModel anime;
  final AppStore? store;
  final AnimeService? service;
  final ReminderService? reminderService;
  @override
  State<DetailPage> createState() => _DetailPageState();
}

class _DetailPageState extends State<DetailPage> {
  late Future<AnimeModel> _detailFuture;
  late final AnimeService _service;
  late final AppStore _store;
  late final ReminderService _reminderService;
  late Future<List<AnimeModel>> _recommendationsFuture;
  final _progressController = TextEditingController();
  DateTime? _detailCachedAt;
  bool? _reminderScheduled;
  bool _reminderBusy = false;
  final _progressForm = GlobalKey<FormState>();

  @override
  void initState() {
    super.initState();
    _service = widget.service ?? AnimeService();
    _store = widget.store ?? AppStore();
    _reminderService = widget.reminderService ?? ReminderService();
    _store.addListener(_storeChanged);
    _store.initialize().then((_) {
      if (mounted) {
        _progressController.text =
            '${_store.watchlistEntries[widget.anime.id]?.progress ?? 0}';
      }
    });
    _progressController.text =
        '${_store.watchlistEntries[widget.anime.id]?.progress ?? 0}';
    _detailFuture = _loadDetail();
    _recommendationsFuture = _loadRecommendations();
    if (_reminderSupported) _loadReminderState();
  }

  bool get _reminderSupported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.macOS ||
          defaultTargetPlatform == TargetPlatform.windows);

  Future<void> _loadReminderState() async {
    setState(() => _reminderBusy = true);
    try {
      final scheduled = await _reminderService.hasReminder(widget.anime);
      if (mounted) setState(() => _reminderScheduled = scheduled);
    } catch (_) {
      // Keep the state unknown; a failed OS query is not evidence of absence.
      if (mounted) setState(() => _reminderScheduled = null);
    } finally {
      if (mounted) setState(() => _reminderBusy = false);
    }
  }

  Future<AnimeModel> _loadDetail() async {
    try {
      final result = await _service.fetchAnimeDetail(widget.anime.id);
      if (result.id == widget.anime.id) {
        await _store.cacheApiResponse('anime:detail:${widget.anime.id}', {
          'data': result.toJson(),
        });
      }
      if (mounted) setState(() => _detailCachedAt = null);
      return result;
    } catch (_) {
      await _store.initialize();
      final cached = _store.getCachedApiResponse(
        'anime:detail:${widget.anime.id}',
      );
      final data = cached?.json['data'];
      if (data is Map && data['mal_id'] == widget.anime.id) {
        if (mounted) setState(() => _detailCachedAt = cached!.cachedAt);
        try {
          return AnimeModel.fromJson(Map<String, dynamic>.from(data));
        } catch (_) {
          // Corrupt cached details must not hide the supplied anime.
        }
      }
      if (mounted) setState(() => _detailCachedAt = null);
      return widget.anime;
    }
  }

  Future<List<AnimeModel>> _loadRecommendations() async {
    try {
      return await _service.fetchRecommendations(widget.anime.id);
    } catch (_) {
      return const [];
    }
  }

  void _storeChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _store.removeListener(_storeChanged);
    if (widget.store == null) _store.dispose();
    if (widget.service == null) _service.close();
    _progressController.dispose();
    super.dispose();
  }

  Widget _content(AnimeModel anime) => _DetailContent(
    anime: anime,
    controls: Form(
      key: _progressForm,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              IconButton(
                key: const Key('favorite-toggle'),
                tooltip: _store.isFavorite(anime.id)
                    ? 'Hapus favorit'
                    : 'Tambah favorit',
                onPressed: () =>
                    _store.toggleFavorite(anime.id, animeJson: anime.toJson()),
                icon: Icon(
                  _store.isFavorite(anime.id)
                      ? Icons.favorite
                      : Icons.favorite_border,
                  color: appLavender,
                ),
              ),
              DropdownButton<WatchlistStatus>(
                key: const Key('watchlist-status'),
                hint: const Text('Tambah ke watchlist'),
                value: _store.watchlistEntries[anime.id]?.status,
                items: WatchlistStatus.values.map((status) {
                  return DropdownMenuItem(
                    value: status,
                    child: Text(_statusLabel(status)),
                  );
                }).toList(),
                onChanged: (status) => _store.setWatchlistStatus(
                  anime.id,
                  status,
                  animeJson: anime.toJson(),
                ),
              ),
              OutlinedButton.icon(
                key: const Key('reminder-toggle'),
                onPressed: !_reminderSupported || _reminderBusy
                    ? null
                    : _reminderScheduled == null
                    ? _loadReminderState
                    : () => _toggleReminder(anime),
                icon: Icon(
                  _reminderScheduled == true
                      ? Icons.notifications_active_outlined
                      : Icons.notifications_none_outlined,
                ),
                label: Text(
                  !_reminderSupported
                      ? kIsWeb
                            ? 'Pengingat tidak didukung di Web'
                            : 'Pengingat tidak didukung di platform ini'
                      : _reminderScheduled == null
                      ? 'Coba periksa pengingat'
                      : _reminderScheduled!
                      ? 'Batalkan pengingat'
                      : 'Atur pengingat',
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          // const Text(
          //   'Pengingat hanya sekali pada waktu yang dipilih; deteksi episode otomatis tidak tersedia.',
          //   style: TextStyle(color: appMuted, fontSize: 12),
          // ),
          const SizedBox(height: 8),
          TextFormField(
            key: const Key('watch-progress'),
            controller: _progressController,
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.done,
            decoration: InputDecoration(
              labelText: 'Episode ditonton',
              suffixText: anime.episodes == null ? null : '/ ${anime.episodes}',
            ),
            validator: (text) {
              final value = int.tryParse(text?.trim() ?? '');
              if (value == null || value < 0) {
                return 'Masukkan jumlah episode minimal 0.';
              }
              if (anime.episodes != null && value > anime.episodes!) {
                return 'Maksimal ${anime.episodes} episode.';
              }
              return null;
            },
            onFieldSubmitted: (_) async {
              if (!_progressForm.currentState!.validate()) return;
              if (!_store.watchlistEntries.containsKey(anime.id)) {
                await _store.setWatchlistStatus(
                  anime.id,
                  WatchlistStatus.planToWatch,
                  animeJson: anime.toJson(),
                );
              }
              await _store.setWatchProgress(
                anime.id,
                int.parse(_progressController.text.trim()),
              );
            },
          ),
        ],
      ),
    ),
    metadata: _metadata(anime),
    recommendations: _recommendations(),
  );

  Widget _metadata(AnimeModel anime) {
    final facts = <String>[
      if (anime.titleEnglish?.isNotEmpty ?? false)
        'English: ${anime.titleEnglish}',
      if (anime.titleJapanese?.isNotEmpty ?? false)
        'Japanese: ${anime.titleJapanese}',
      if (anime.titleSynonyms.isNotEmpty)
        'Synonyms: ${anime.titleSynonyms.join(', ')}',
      if (anime.source?.isNotEmpty ?? false) 'Source: ${anime.source}',
      if (anime.duration?.isNotEmpty ?? false) 'Duration: ${anime.duration}',
      if (anime.rating?.isNotEmpty ?? false) 'Rating: ${anime.rating}',
      if (anime.season?.isNotEmpty ?? false) 'Season: ${anime.season}',
      if (anime.airedFrom != null) 'Aired: ${_formatDate(anime.airedFrom!)}',
      if (anime.rank != null) 'Rank: #${anime.rank}',
      if (anime.popularity != null) 'Popularity: #${anime.popularity}',
      if (anime.members != null) 'Members: ${anime.members}',
      if (anime.favorites != null) 'Favorites: ${anime.favorites}',
      if (_detailCachedAt != null)
        'Cached detail: ${_formatDate(_detailCachedAt!)}',
    ];
    final links = [
      anime.url,
      anime.trailerUrl,
    ].whereType<String>().where(_isSafeExternalUrl).toSet().toList();
    if (facts.isEmpty &&
        anime.studios.isEmpty &&
        anime.producers.isEmpty &&
        links.isEmpty) {
      return const SizedBox.shrink();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Informasi',
          style: Theme.of(context).textTheme.titleMedium
              ?.copyWith(color: appLavender, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        ...facts.map(
          (fact) => Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text(fact),
          ),
        ),
        if (anime.studios.isNotEmpty)
          Text('Studios: ${anime.studios.join(', ')}'),
        if (anime.producers.isNotEmpty)
          Text('Producers: ${anime.producers.join(', ')}'),
        if (links.isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: links
                .map(
                  (url) => _ExternalLink(
                    url: url,
                    label: url == anime.trailerUrl ? 'Trailer' : 'Buka halaman',
                  ),
                )
                .toList(),
          ),
        ],
      ],
    );
  }

  Widget _recommendations() => FutureBuilder<List<AnimeModel>>(
    future: _recommendationsFuture,
    builder: (context, snapshot) {
      final recommendations = snapshot.data ?? const <AnimeModel>[];
      if (recommendations.isEmpty) return const SizedBox.shrink();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Rekomendasi',
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(color: appLavender, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          ...recommendations.map(
            (recommendation) => ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(recommendation.title),
              subtitle: Text(recommendation.type),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _openRecommendation(recommendation),
            ),
          ),
        ],
      );
    },
  );

  static String _formatDate(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';

  static bool _isSafeExternalUrl(String value) {
    final uri = Uri.tryParse(value);
    return uri != null &&
        (uri.scheme == 'http' || uri.scheme == 'https') &&
        uri.hasAuthority;
  }

  static String _statusLabel(WatchlistStatus status) => switch (status) {
    WatchlistStatus.planToWatch => 'Plan to watch',
    WatchlistStatus.watching => 'Watching',
    WatchlistStatus.completed => 'Completed',
    WatchlistStatus.onHold => 'On hold',
    WatchlistStatus.dropped => 'Dropped',
  };

  void _retry() {
    setState(() {
      _detailFuture = _loadDetail();
    });
  }

  Future<void> _toggleReminder(AnimeModel anime) async {
    if (!_reminderSupported || _reminderBusy) return;
    setState(() => _reminderBusy = true);
    try {
      if (_reminderScheduled == true) {
        await _reminderService.cancelAnimeReminder(anime);
        if (mounted) {
          setState(() => _reminderScheduled = false);
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Pengingat dibatalkan.')),
          );
        }
        return;
      }
      final date = await showDatePicker(
        context: context,
        firstDate: DateTime.now(),
        lastDate: DateTime.now().add(const Duration(days: 3650)),
        initialDate: DateTime.now().add(const Duration(days: 1)),
      );
      if (date == null || !mounted) return;
      final time = await showTimePicker(
        context: context,
        initialTime: TimeOfDay.now(),
      );
      if (time == null || !mounted) return;
      final scheduledAt = DateTime(
        date.year,
        date.month,
        date.day,
        time.hour,
        time.minute,
      );
      if (!scheduledAt.isAfter(DateTime.now())) {
        throw ArgumentError('Pilih waktu pengingat di masa depan.');
      }
      await _reminderService.scheduleAnimeReminder(anime, scheduledAt);
      if (mounted) {
        setState(() => _reminderScheduled = true);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Pengingat satu kali dijadwalkan. Deteksi episode otomatis tidak tersedia.',
            ),
          ),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Pengingat gagal: $error')));
      }
    } finally {
      if (mounted) setState(() => _reminderBusy = false);
    }
  }

  void _openRecommendation(AnimeModel anime) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => DetailPage(
          anime: anime,
          store: _store,
          service: _service,
          reminderService: _reminderService,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Detail Anime')),
      body: FutureBuilder<AnimeModel>(
        future: _detailFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return _content(widget.anime);
          }
          if (snapshot.hasError) {
            return _MessageState(
              icon: Icons.cloud_off,
              title: 'Gagal memuat detail',
              message: '${snapshot.error}',
              onRetry: _retry,
            );
          }
          return _content(snapshot.data ?? widget.anime);
        },
      ),
    );
  }
}

class _DetailContent extends StatelessWidget {
  const _DetailContent({
    required this.anime,
    required this.controls,
    required this.metadata,
    required this.recommendations,
  });
  final AnimeModel anime;
  final Widget controls;
  final Widget metadata;
  final Widget recommendations;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _Poster(url: anime.imageUrl, width: 145, height: 205),
                  const SizedBox(width: 18),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          anime.title,
                          style: Theme.of(context).textTheme.headlineSmall
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 14),
                        _Rating(score: anime.score, scoredBy: anime.scoredBy),
                        const SizedBox(height: 14),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            _Badge(
                              icon: Icons.movie_outlined,
                              text: anime.type,
                            ),
                            _Badge(
                              icon: Icons.playlist_play,
                              text: '${anime.episodes ?? '-'} episode',
                            ),
                            _Badge(
                              icon: Icons.calendar_month,
                              text: '${anime.year ?? '-'}',
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              controls,
              const SizedBox(height: 24),
              metadata,
              const SizedBox(height: 24),
              Text(
                'Status',
                style: Theme.of(context).textTheme.titleMedium
                    ?.copyWith(color: appLavender, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              Text(anime.status),
              if (anime.genres.isNotEmpty) ...[
                const SizedBox(height: 20),
                Text(
                  'Genre',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: appLavender,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: anime.genres
                      .map((genre) => Chip(label: Text(genre)))
                      .toList(),
                ),
              ],
              const SizedBox(height: 20),
              Text(
                'Sinopsis',
                style: Theme.of(context).textTheme.titleMedium
                    ?.copyWith(color: appLavender, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Text(
                anime.synopsis,
                style: const TextStyle(color: appMuted, height: 1.55),
              ),
              const SizedBox(height: 24),
              recommendations,
            ],
          ),
        ),
      ),
    );
  }
}

class _Poster extends StatelessWidget {
  const _Poster({required this.url, required this.width, required this.height});
  final String url;
  final double width;
  final double height;
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(14),
    child: SafeAnimeImage(url: url, width: width, height: height),
  );
}

class _ExternalLink extends StatelessWidget {
  const _ExternalLink({required this.url, required this.label});
  final String url;
  final String label;

  Future<void> _open(BuildContext context) async {
    final uri = Uri.tryParse(url);
    if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https')) return;
    try {
      final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!opened && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Tautan tidak dapat dibuka.')),
        );
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Tautan tidak dapat dibuka.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
    key: Key('external-link:$url'),
    onPressed: () => _open(context),
    icon: const Icon(Icons.open_in_new, size: 16),
    label: Text(label),
  );
}

class _Rating extends StatelessWidget {
  const _Rating({required this.score, required this.scoredBy});
  final double score;
  final int? scoredBy;

  @override
  Widget build(BuildContext context) {
    final labelColor = Theme.of(context).colorScheme.onSurfaceVariant;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.star, color: appGold, size: 20),
        const SizedBox(width: 5),
        Text(
          score == 0 ? 'Belum ada rating' : score.toStringAsFixed(1),
          style: const TextStyle(color: appGold, fontWeight: FontWeight.bold),
        ),
        if (scoredBy != null) ...[
          const SizedBox(width: 8),
          Text(
            '${_formatCount(scoredBy!)} penilai',
            style: TextStyle(color: labelColor, fontSize: 12),
          ),
        ],
      ],
    );
  }

  static String _formatCount(int value) {
    final digits = value.toString();
    final buffer = StringBuffer();
    for (var index = 0; index < digits.length; index++) {
      if (index > 0 && (digits.length - index) % 3 == 0) buffer.write('.');
      buffer.write(digits[index]);
    }
    return buffer.toString();
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      key: Key('anime-badge:$text'),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: colorScheme.onSurfaceVariant),
          const SizedBox(width: 5),
          Text(
            text,
            style: TextStyle(color: colorScheme.onSurface, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

class _MessageState extends StatelessWidget {
  const _MessageState({
    required this.icon,
    required this.title,
    required this.message,
    required this.onRetry,
  });
  final IconData icon;
  final String title;
  final String message;
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: appLavender, size: 54),
          const SizedBox(height: 14),
          Text(
            title,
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
            onPressed: onRetry,
            icon: const Icon(Icons.refresh),
            label: const Text('Coba Lagi'),
          ),
        ],
      ),
    ),
  );
}
