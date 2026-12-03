import 'dart:typed_data';

import 'package:anilist_mini/widgets/safe_anime_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('rejects a redirect before requesting its destination', () async {
    final client = MockClient((request) async {
      expect(request.url.host, 'cdn.myanimelist.net');
      expect(request.headers['accept'], isNull);
      return http.Response(
        '',
        302,
        headers: {'location': 'https://evil.example/poster.jpg'},
      );
    });
    final bytes = await loadSafePosterBytes(
      Uri.parse('https://cdn.myanimelist.net/images/anime/1/1.jpg'),
      client: client,
    );
    expect(bytes, isNull);
  });

  testWidgets('renders approved poster bytes without following redirects', (
    tester,
  ) async {
    await tester.pumpWidget(
      SafeArea(
        child: MaterialApp(
          home: SafeAnimeImage(
            url: 'https://cdn.myanimelist.net/images/anime/1/1.jpg',
            loader: (_) async => Uint8List.fromList(<int>[0, 1, 2]),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.byType(Image), findsOneWidget);
  });

  testWidgets('redirect rejection renders the safe fallback', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: SafeAnimeImage(
          url: 'https://cdn.myanimelist.net/images/anime/1/1.jpg',
          loader: (_) async => null,
        ),
      ),
    );
    await tester.pump();
    expect(find.byType(Image), findsNothing);
    expect(find.byIcon(Icons.broken_image_outlined), findsOneWidget);
  });

  for (final url in [
    'http://cdn.myanimelist.net/poster.jpg',
    'https://cdn.myanimelist.net.evil.example/poster.jpg',
    'https://evil.example@cdn.myanimelist.net/poster.jpg',
    'https://cdn.myanimelist.net:8443/poster.jpg',
    'https://127.0.0.1/poster.jpg',
    'https://localhost/poster.jpg',
    'not a url',
  ]) {
    testWidgets('blocks untrusted poster URL: $url', (tester) async {
      await tester.pumpWidget(MaterialApp(home: SafeAnimeImage(url: url)));
      expect(find.byType(Image), findsNothing);
      expect(find.byIcon(Icons.broken_image_outlined), findsOneWidget);
    });
  }
}
