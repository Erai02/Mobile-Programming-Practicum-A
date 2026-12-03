import 'package:flutter/material.dart';

import '../services/app_store.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key, required this.store});

  final AppStore store;

  Future<void> _confirmAndRun(
    BuildContext context, {
    required String title,
    required String message,
    required String confirmKey,
    required Future<void> Function() action,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            key: Key(confirmKey),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirmed == true) await action();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: store,
    builder: (context, _) => Scaffold(
      appBar: AppBar(title: const Text('Pengaturan')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Tema', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          SegmentedButton<ThemeMode>(
            segments: const [
              ButtonSegment(
                value: ThemeMode.system,
                icon: Icon(Icons.settings_brightness),
                label: Text('Sistem'),
              ),
              ButtonSegment(
                value: ThemeMode.light,
                icon: Icon(Icons.light_mode),
                label: Text('Terang'),
              ),
              ButtonSegment(
                value: ThemeMode.dark,
                icon: Icon(Icons.dark_mode),
                label: Text('Gelap'),
              ),
            ],
            selected: {store.themeMode},
            onSelectionChanged: (selection) =>
                store.setThemeMode(selection.first),
          ),
          const SizedBox(height: 24),
          ListTile(
            key: const Key('clear-history'),
            leading: const Icon(Icons.history),
            title: const Text('Hapus riwayat pencarian'),
            subtitle: Text('${store.searchHistory.length} pencarian tersimpan'),
            onTap: () => _confirmAndRun(
              context,
              title: 'Hapus riwayat?',
              message: 'Semua pencarian tersimpan akan dihapus.',
              confirmKey: 'confirm-clear-history',
              action: store.clearSearchHistory,
            ),
          ),
          ListTile(
            key: const Key('clear-cache'),
            leading: const Icon(Icons.cached),
            title: const Text('Bersihkan cache API'),
            subtitle: const Text('Data akan diunduh kembali saat diperlukan.'),
            onTap: () => _confirmAndRun(
              context,
              title: 'Bersihkan cache?',
              message: 'Data API tersimpan akan dihapus.',
              confirmKey: 'confirm-clear-cache',
              action: store.clearApiCache,
            ),
          ),
          const Divider(),
          const ListTile(
            leading: Icon(Icons.info_outline),
            title: Text('AniList Mini'),
            subtitle: Text('Data anime dari Tenrai API, kompatibel Jikan v4.'),
          ),
        ],
      ),
    ),
  );
}
