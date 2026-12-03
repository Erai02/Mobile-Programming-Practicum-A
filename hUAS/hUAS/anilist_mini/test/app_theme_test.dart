import 'package:anilist_mini/main.dart';
import 'package:anilist_mini/services/app_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('applies persisted theme and reacts to theme changes', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final store = AppStore();
    await store.initialize();
    await store.setThemeMode(ThemeMode.light);
    await tester.pumpWidget(
      AniListMiniApp(
        store: store,
        home: const Scaffold(body: Text('Theme probe')),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      Theme.of(tester.element(find.text('Theme probe'))).brightness,
      Brightness.light,
    );
    await store.setThemeMode(ThemeMode.dark);
    await tester.pumpAndSettle();
    expect(
      Theme.of(tester.element(find.text('Theme probe'))).brightness,
      Brightness.dark,
    );
  });
}
