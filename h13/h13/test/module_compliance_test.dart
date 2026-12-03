import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:flutter_crud_api/main.dart';

void main() {
  testWidgets('tipografi Google Fonts dan warna sesuai modul secara offline', (
    tester,
  ) async {
    await tester.pumpWidget(const MyApp());
    expect(find.text('Demo CRUD client-server'), findsOneWidget);
    final fab = tester.widget<FloatingActionButton>(
      find.byType(FloatingActionButton),
    );
    expect(fab.backgroundColor, Colors.indigo.shade900);
    expect(fab.foregroundColor, Colors.white);
    final theme = Theme.of(tester.element(find.byType(Scaffold)));
    expect(theme.textTheme.bodyMedium?.fontFamily, 'Open Sans');
    await tester.pumpWidget(
      MaterialApp(
        home: HomePage(
          createdPost: Post(
            id: 101,
            userId: 1,
            title: 'Andi',
            body: 'Developer',
            createdAt: DateTime.utc(2026, 11, 9),
          ),
          client: MockClient((_) async => http.Response('', 200)),
        ),
      ),
    );
    final title = tester.widget<Text>(find.text('Andi'));
    expect(title.style?.fontFamily, startsWith('Montserrat_'));
    expect(title.style?.fontSize, 26);
    final body = tester.widget<Text>(find.text('Developer'));
    expect(body.style?.fontFamily, startsWith('OpenSans_'));
    expect(body.style?.fontSize, 18);
    final card = tester.widget<Card>(find.byType(Card));
    expect(
      (card.shape! as RoundedRectangleBorder).borderRadius,
      BorderRadius.circular(20),
    );
  });

  testWidgets('menu post berada pada baris judul kartu', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: HomePage(
          createdPost: Post(
            id: 101,
            userId: 1,
            title: 'Andi',
            body: 'Developer',
            createdAt: DateTime.utc(2026, 11, 9),
          ),
          client: MockClient((_) async => http.Response('', 200)),
        ),
      ),
    );
    final menu = find.byType(PopupMenuButton<String>);
    expect(
      find.ancestor(of: menu, matching: find.byType(Card)),
      findsOneWidget,
    );
    final titleRow = find.ancestor(
      of: find.text('Andi'),
      matching: find.byType(Row),
    );
    expect(titleRow, findsOneWidget);
    expect(find.descendant(of: titleRow, matching: menu), findsOneWidget);
    expect(
      find.descendant(of: find.byType(AppBar), matching: menu),
      findsNothing,
    );
  });
}
