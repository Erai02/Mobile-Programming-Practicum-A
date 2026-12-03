import 'dart:convert';

import 'package:anilist_mini/models/anime_model.dart';
import 'package:anilist_mini/pages/home_page.dart';
import 'package:anilist_mini/pages/schedule_page.dart';
import 'package:anilist_mini/services/anime_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

final unsafeEntry = <String, dynamic>{
  'mal_id': 1,
  'title': 'Unsafe poster',
  'images': {
    'jpg': {'image_url': 'http://127.0.0.1:8080/private'},
  },
};

class ImageService extends AnimeService {
  @override
  Future<AnimePage> fetchTopAnimePage({int page = 1}) async => AnimePage(
    items: [AnimeModel.fromJson(unsafeEntry)],
    hasNextPage: false,
    page: page,
  );
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('home never constructs a network image for a private URL', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(home: HomePage(service: ImageService())),
    );
    await tester.pumpAndSettle();
    expect(find.text('Unsafe poster'), findsOneWidget);
    expect(find.byType(Image), findsNothing);
    expect(find.byIcon(Icons.broken_image_outlined), findsOneWidget);
  });

  testWidgets('schedule never constructs a network image for a private URL', (
    tester,
  ) async {
    final client = MockClient(
      (_) async => http.Response(
        jsonEncode({
          'data': [unsafeEntry],
        }),
        200,
      ),
    );
    await tester.pumpWidget(MaterialApp(home: SchedulePage(client: client)));
    await tester.pumpAndSettle();
    expect(find.text('Unsafe poster'), findsOneWidget);
    expect(find.byType(Image), findsNothing);
    expect(find.byIcon(Icons.broken_image_outlined), findsOneWidget);
  });
}
