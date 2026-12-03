import 'package:flutter/material.dart';

import 'pages/home_page.dart';
import 'services/app_store.dart';

const appBackground = Color(0xFF10101C);
const appSurface = Color(0xFF1C1B2B);
const appPurple = Color(0xFF8B5CF6);
const appLavender = Color(0xFFB39BFF);
const appMuted = Color(0xFFA9A5BC);
const appGold = Color(0xFFF8C95C);

void main() { 
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const AniListMiniApp());
}

class AniListMiniApp extends StatefulWidget {
  const AniListMiniApp({super.key, this.store, this.home});

  final AppStore? store;
  final Widget? home;

  @override
  State<AniListMiniApp> createState() => _AniListMiniAppState();
}

class _AniListMiniAppState extends State<AniListMiniApp> {
  late final AppStore _store;

  @override
  void initState() {
    super.initState();
    _store = widget.store ?? AppStore();
    _store.initialize();
  }

  @override
  void dispose() {
    if (widget.store == null) _store.dispose();
    super.dispose();
  }

  ThemeData _theme(Brightness brightness) {
    final scheme = ColorScheme.fromSeed(
      seedColor: appPurple,
      brightness: brightness,
      surface: brightness == Brightness.dark ? appSurface : null,
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: brightness == Brightness.dark
          ? appBackground
          : scheme.surface,
      appBarTheme: AppBarTheme(
        backgroundColor: brightness == Brightness.dark
            ? appBackground
            : scheme.surface,
        foregroundColor: scheme.onSurface,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surfaceContainerHighest,
        hintStyle: TextStyle(color: scheme.onSurfaceVariant),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: scheme.primary),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _store,
    builder: (context, _) => MaterialApp(
      title: 'AniList Mini',
      debugShowCheckedModeBanner: false,
      theme: _theme(Brightness.light),
      darkTheme: _theme(Brightness.dark),
      themeMode: _store.themeMode,
      home: widget.home ?? HomePage(store: _store),
    ),
  );
}
