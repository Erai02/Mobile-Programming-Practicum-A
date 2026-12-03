import 'dart:convert';

import 'package:anilist_mini/pages/schedule_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  testWidgets(
    'retry reloads schedule without returning a Future from setState',
    (tester) async {
      var requests = 0;
      final client = MockClient((_) async {
        requests++;
        return requests == 1
            ? http.Response('', 503)
            : http.Response('{"data":[]}', 200);
      });
      await tester.pumpWidget(MaterialApp(home: SchedulePage(client: client)));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Coba Lagi'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(requests, 2);
      expect(find.text('Tidak ada jadwal untuk hari ini'), findsOneWidget);
    },
  );

  testWidgets('loads Tenrai schedule for the selected day', (tester) async {
    final requestedUris = <Uri>[];
    final client = MockClient((request) async {
      requestedUris.add(request.url);
      return http.Response(
        jsonEncode({
          'data': [
            {
              'mal_id': 1,
              'title': 'Scheduled Anime',
              'type': 'TV',
              'episodes': 12,
              'images': {
                'jpg': {'image_url': ''},
              },
              'broadcast': {
                'day': 'Mondays',
                'time': '18:00',
                'timezone': 'Asia/Tokyo',
                'string': 'Mondays at 18:00 (JST)',
              },
            },
          ],
        }),
        200,
      );
    });

    await tester.pumpWidget(
      MaterialApp(
        home: SchedulePage(client: client, initialDay: 'monday'),
      ),
    );
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    await tester.pumpAndSettle();

    expect(requestedUris, hasLength(1));
    expect(requestedUris.single.scheme, 'https');
    expect(requestedUris.single.host, 'api.tenrai.org');
    expect(requestedUris.single.path, '/v1/schedules');
    expect(requestedUris.single.queryParameters['filter'], 'monday');
    expect(requestedUris.single.queryParameters['limit'], '50');
    expect(find.text('Scheduled Anime'), findsOneWidget);
    expect(find.text('Mondays at 18:00 (JST)'), findsOneWidget);
  });

  testWidgets('switching day requests the newly selected day', (tester) async {
    final requestedUris = <Uri>[];
    final client = MockClient((request) async {
      requestedUris.add(request.url);
      return http.Response('{"data":[]}', 200);
    });

    await tester.pumpWidget(
      MaterialApp(
        home: SchedulePage(client: client, initialDay: 'monday'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sel'));
    await tester.pumpAndSettle();

    expect(requestedUris, hasLength(2));
    expect(requestedUris.last.queryParameters['filter'], 'tuesday');
    expect(find.text('Tidak ada jadwal untuk hari ini'), findsOneWidget);
  });

  testWidgets('loads all pages for a day without hiding later anime', (
    tester,
  ) async {
    final requestedPages = <String?>[];
    final client = MockClient((request) async {
      requestedPages.add(request.url.queryParameters['page']);
      final first = requestedPages.length == 1;
      return http.Response(
        jsonEncode({
          'pagination': {'has_next_page': first},
          'data': [
            {
              'mal_id': first ? 1 : 2,
              'title': first ? 'First page' : 'Second page',
            },
          ],
        }),
        200,
      );
    });

    await tester.pumpWidget(
      MaterialApp(
        home: SchedulePage(client: client, initialDay: 'monday'),
      ),
    );
    await tester.pumpAndSettle();

    expect(requestedPages, ['1', '2']);
    expect(find.text('First page'), findsOneWidget);
    expect(find.text('Second page'), findsOneWidget);
  });

  testWidgets('shows a retryable error when the API request fails', (
    tester,
  ) async {
    final client = MockClient((_) async => http.Response('', 503));

    await tester.pumpWidget(
      MaterialApp(
        home: SchedulePage(client: client, initialDay: 'monday'),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Jadwal gagal dimuat'), findsOneWidget);
    expect(find.text('Coba Lagi'), findsOneWidget);
  });

  testWidgets('offline requests display an actionable network message', (
    tester,
  ) async {
    final client = MockClient(
      (_) async => throw http.ClientException('offline'),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: SchedulePage(client: client, initialDay: 'monday'),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Tidak dapat terhubung ke Tenrai. Periksa koneksi internet Anda.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('broadcast without summary retains the known time and timezone', (
    tester,
  ) async {
    final client = MockClient(
      (_) async => http.Response(
        jsonEncode({
          'data': [
            {
              'mal_id': 9,
              'title': 'Structured broadcast',
              'broadcast': {'time': '18:30', 'timezone': 'Asia/Tokyo'},
            },
          ],
        }),
        200,
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: SchedulePage(client: client, initialDay: 'monday'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('18:30 • Asia/Tokyo'), findsOneWidget);
  });
}
