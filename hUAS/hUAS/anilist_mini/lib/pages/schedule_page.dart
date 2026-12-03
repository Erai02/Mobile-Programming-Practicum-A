import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../widgets/safe_anime_image.dart';

class ScheduleException implements Exception {
  const ScheduleException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Weekly anime broadcast calendar backed by Tenrai's Jikan-compatible API.
///
/// Pass [client] in tests or when the parent application manages HTTP clients.
/// [onAnimeTap] lets the host decide how to open an anime detail page without
/// coupling this standalone page to the app's navigation or model classes.
class SchedulePage extends StatefulWidget {
  const SchedulePage({
    super.key,
    this.client,
    this.initialDay,
    this.onAnimeTap,
  });

  final http.Client? client;
  final String? initialDay;
  final ValueChanged<int>? onAnimeTap;

  @override
  State<SchedulePage> createState() => _SchedulePageState();
}

class _SchedulePageState extends State<SchedulePage> {
  static const _endpoint = 'https://api.tenrai.org/v1/schedules';
  static const _days = <_ScheduleDay>[
    _ScheduleDay('monday', 'Sen'),
    _ScheduleDay('tuesday', 'Sel'),
    _ScheduleDay('wednesday', 'Rab'),
    _ScheduleDay('thursday', 'Kam'),
    _ScheduleDay('friday', 'Jum'),
    _ScheduleDay('saturday', 'Sab'),
    _ScheduleDay('sunday', 'Min'),
  ];

  late final http.Client _client;
  late final bool _ownsClient;
  late String _selectedDay;
  late Future<List<_ScheduleAnime>> _scheduleFuture;

  @override
  void initState() {
    super.initState();
    _ownsClient = widget.client == null;
    _client = widget.client ?? http.Client();
    _selectedDay = _validDay(widget.initialDay) ?? _todayFilter();
    _scheduleFuture = _fetchSchedule(_selectedDay);
  }

  @override
  void dispose() {
    if (_ownsClient) _client.close();
    super.dispose();
  }

  String? _validDay(String? value) {
    final normalized = value?.trim().toLowerCase();
    return _days.any((day) => day.filter == normalized) ? normalized : null;
  }

  String _todayFilter() {
    final weekday = DateTime.now().weekday;
    return _days[weekday - 1].filter;
  }

  void _reload() {
    setState(() {
      _scheduleFuture = _fetchSchedule(_selectedDay);
    });
  }

  void _selectDay(String day) {
    if (day == _selectedDay) return;
    setState(() {
      _selectedDay = day;
      _scheduleFuture = _fetchSchedule(day);
    });
  }

  Future<List<_ScheduleAnime>> _fetchSchedule(String day) async {
    final results = <_ScheduleAnime>[];
    for (var page = 1; page <= 20; page++) {
      final uri = Uri.parse(_endpoint).replace(
        queryParameters: {
          'filter': day,
          'limit': '50',
          'page': '$page',
          'sfw': '',
        },
      );
      late final http.Response response;
      try {
        response = await _client.get(uri).timeout(const Duration(seconds: 15));
      } on TimeoutException {
        throw const ScheduleException(
          'Permintaan terlalu lama. Periksa koneksi internet Anda.',
        );
      } on http.ClientException {
        throw const ScheduleException(
          'Tidak dapat terhubung ke Tenrai. Periksa koneksi internet Anda.',
        );
      } catch (_) {
        throw const ScheduleException(
          'Terjadi kesalahan saat mengambil jadwal.',
        );
      }
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw ScheduleException(
          response.statusCode == 429
              ? 'Terlalu banyak permintaan. Tunggu sebentar lalu coba lagi.'
              : 'Server mengembalikan kesalahan (HTTP ${response.statusCode}).',
        );
      }
      try {
        final decoded = jsonDecode(response.body) as Map<String, dynamic>;
        final data = decoded['data'] as List<dynamic>?;
        if (data == null) {
          throw const ScheduleException(
            'Format jadwal dari server tidak sesuai.',
          );
        }
        results.addAll(
          data.map(
            (item) => _ScheduleAnime.fromJson(item as Map<String, dynamic>),
          ),
        );
        final pagination = decoded['pagination'] as Map<String, dynamic>?;
        if (pagination?['has_next_page'] != true) return results;
      } on ScheduleException {
        rethrow;
      } catch (_) {
        throw const ScheduleException(
          'Data jadwal dari server tidak dapat dibaca.',
        );
      }
      // Avoid hammering Tenrai when a day has multiple pages.
      await Future<void>.delayed(const Duration(milliseconds: 400));
    }
    throw const ScheduleException('Jadwal terlalu panjang untuk dimuat.');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            Icon(Icons.calendar_month_outlined),
            SizedBox(width: 10),
            Text('Jadwal Tayang'),
          ],
        ),
        actions: [
          IconButton(
            onPressed: _reload,
            tooltip: 'Muat ulang jadwal',
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 900),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 16, 16, 4),
                  child: Text(
                    'Kalender anime mingguan',
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 0, 16, 14),
                  child: Text(
                    'Waktu mengikuti zona tayang yang tercantum pada setiap anime.',
                  ),
                ),
                SizedBox(
                  height: 46,
                  child: ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    scrollDirection: Axis.horizontal,
                    itemCount: _days.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (context, index) {
                      final day = _days[index];
                      return ChoiceChip(
                        label: Text(day.label),
                        selected: day.filter == _selectedDay,
                        onSelected: (_) => _selectDay(day.filter),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 10),
                Expanded(
                  child: FutureBuilder<List<_ScheduleAnime>>(
                    future: _scheduleFuture,
                    builder: (context, snapshot) {
                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      if (snapshot.hasError) {
                        return _ScheduleMessage(
                          icon: Icons.cloud_off_outlined,
                          title: 'Jadwal gagal dimuat',
                          message: snapshot.error is ScheduleException
                              ? '${snapshot.error}'
                              : 'Tidak dapat memuat jadwal. Periksa koneksi internet Anda.',
                          onRetry: _reload,
                        );
                      }
                      final anime = snapshot.data ?? const <_ScheduleAnime>[];
                      if (anime.isEmpty) {
                        return _ScheduleMessage(
                          icon: Icons.event_busy_outlined,
                          title: 'Tidak ada jadwal untuk hari ini',
                          message: 'Pilih hari lain atau muat ulang jadwal.',
                          onRetry: _reload,
                        );
                      }
                      return ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                        itemCount: anime.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (context, index) => _ScheduleCard(
                          anime: anime[index],
                          onTap: widget.onAnimeTap,
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ScheduleMessage extends StatelessWidget {
  const _ScheduleMessage({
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
          Icon(icon, size: 52),
          const SizedBox(height: 12),
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 6),
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 14),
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

class _ScheduleDay {
  const _ScheduleDay(this.filter, this.label);
  final String filter;
  final String label;
}

class _ScheduleAnime {
  const _ScheduleAnime({
    required this.id,
    required this.title,
    required this.imageUrl,
    required this.broadcast,
    required this.type,
    required this.episodes,
  });

  factory _ScheduleAnime.fromJson(Map<String, dynamic> json) {
    final images = json['images'] as Map<String, dynamic>?;
    final jpg = images?['jpg'] as Map<String, dynamic>?;
    final broadcast = json['broadcast'] as Map<String, dynamic>?;
    final broadcastText = broadcast?['string'] as String?;
    final time = broadcast?['time'] as String?;
    final timezone = broadcast?['timezone'] as String?;
    final structuredBroadcast = [
      if (time?.trim().isNotEmpty == true) time!.trim(),
      if (timezone?.trim().isNotEmpty == true) timezone!.trim(),
    ].join(' • ');
    return _ScheduleAnime(
      id: (json['mal_id'] as num?)?.toInt() ?? 0,
      title: json['title'] as String? ?? 'Judul tidak tersedia',
      imageUrl: jpg?['image_url'] as String? ?? '',
      broadcast: broadcastText?.trim().isNotEmpty == true
          ? broadcastText!
          : structuredBroadcast.isNotEmpty
          ? structuredBroadcast
          : 'Waktu tayang belum tersedia',
      type: json['type'] as String? ?? 'Anime',
      episodes: (json['episodes'] as num?)?.toInt(),
    );
  }

  final int id;
  final String title;
  final String imageUrl;
  final String broadcast;
  final String type;
  final int? episodes;
}

class _ScheduleCard extends StatelessWidget {
  const _ScheduleCard({required this.anime, this.onTap});
  final _ScheduleAnime anime;
  final ValueChanged<int>? onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap == null ? null : () => onTap!(anime.id),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: SizedBox(
                  width: 68,
                  height: 96,
                  child: SafeAnimeImage(url: anime.imageUrl),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      anime.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        const Icon(Icons.schedule, size: 17),
                        const SizedBox(width: 6),
                        Expanded(child: Text(anime.broadcast)),
                      ],
                    ),
                    const SizedBox(height: 7),
                    Text(
                      '${anime.type} • ${anime.episodes == null ? "? episode" : "${anime.episodes} episode"}',
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
