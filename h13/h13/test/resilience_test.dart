import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:flutter_crud_api/main.dart';

Post samplePost() => Post(
  id: 101,
  userId: 1,
  title: 'Andi',
  body: 'Developer',
  createdAt: DateTime.utc(2026, 11, 9, 3, 4),
);

Future<void> openMenu(WidgetTester tester, String action) async {
  await tester.tap(find.byType(PopupMenuButton<String>));
  await tester.pumpAndSettle();
  await tester.tap(find.text(action));
  await tester.pumpAndSettle();
}

Future<void> submitPost(WidgetTester tester) async {
  await tester.tap(find.byTooltip('Tambah Post'));
  await tester.pumpAndSettle();
  await tester.enterText(find.byKey(const Key('titleField')), 'Andi');
  await tester.enterText(find.byKey(const Key('bodyField')), 'Developer');
  await tester.tap(find.text('Simpan'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
  await tester.pump();
}

void main() {
  testWidgets('tanggal WIB selalu UTC+7 dan tema sesuai modul', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: HomePage(
          createdPost: samplePost(),
          client: MockClient((_) async => http.Response('', 200)),
        ),
      ),
    );
    expect(find.text('09/11/2026 10:04 WIB'), findsOneWidget);
    await tester.pumpWidget(const MyApp());
    final theme = Theme.of(tester.element(find.byType(Scaffold)));
    expect(theme.scaffoldBackgroundColor, Colors.blueGrey.shade50);
    expect(theme.textTheme.bodyMedium?.fontFamily, 'Open Sans');
  });

  testWidgets('pembatalan dialog tidak mengirim request dan controller aman', (
    tester,
  ) async {
    var count = 0;
    final client = MockClient((_) async {
      count++;
      return http.Response('', 200);
    });
    await tester.pumpWidget(MyApp(client: client));
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.byTooltip('Tambah Post'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('titleField')), 'Uji');
      await tester.tap(find.text('Batal'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
    expect(count, 0);
  });

  testWidgets('update terisi otomatis dan gagal tidak mengubah post', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: HomePage(
          createdPost: samplePost(),
          client: MockClient((_) async => http.Response('', 500)),
        ),
      ),
    );
    await openMenu(tester, 'Update');
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('titleField')))
          .controller
          ?.text,
      'Andi',
    );
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('bodyField')))
          .controller
          ?.text,
      'Developer',
    );
    await tester.enterText(find.byKey(const Key('titleField')), 'Berubah');
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    expect(find.text('Gagal memperbarui post (HTTP 500)'), findsOneWidget);
    expect(find.text('Andi'), findsOneWidget);
    expect(find.text('ID: 101'), findsOneWidget);
    expect(
      tester.widget<SnackBar>(find.byType(SnackBar)).backgroundColor,
      Colors.red.shade700,
    );
  });

  testWidgets('hapus batal tidak mengirim request dan gagal menjaga post', (
    tester,
  ) async {
    var count = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: HomePage(
          createdPost: samplePost(),
          client: MockClient((_) async {
            count++;
            return http.Response('', 403);
          }),
        ),
      ),
    );
    await openMenu(tester, 'Delete');
    await tester.tap(find.text('Batal'));
    await tester.pumpAndSettle();
    expect(count, 0);
    await openMenu(tester, 'Delete');
    await tester.tap(find.text('Hapus'));
    await tester.pumpAndSettle();
    expect(count, 1);
    expect(find.text('Gagal menghapus post (HTTP 403)'), findsOneWidget);
    expect(find.text('ID: 101'), findsOneWidget);
  });

  testWidgets('koneksi lambat mengunci tombol dan menampilkan progres', (
    tester,
  ) async {
    final response = Completer<http.Response>();
    var count = 0;
    await tester.pumpWidget(
      MyApp(
        client: MockClient((_) {
          count++;
          return response.future;
        }),
      ),
    );
    await submitPost(tester);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump();
    expect(
      tester
          .widget<FloatingActionButton>(find.byType(FloatingActionButton))
          .onPressed,
      isNull,
    );
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    response.complete(
      http.Response(
        jsonEncode({
          'id': 101,
          'userId': 1,
          'title': 'Andi',
          'body': 'Developer',
        }),
        201,
      ),
    );
    await tester.pumpAndSettle();
    expect(count, 1);
    expect(find.byType(LinearProgressIndicator), findsNothing);
    expect(
      tester.widget<SnackBar>(find.byType(SnackBar)).backgroundColor,
      Colors.green.shade700,
    );
  });

  testWidgets('timeout dan kegagalan jaringan tampil tanpa crash', (
    tester,
  ) async {
    final response = Completer<http.Response>();
    await tester.pumpWidget(MyApp(client: MockClient((_) => response.future)));
    await submitPost(tester);
    await tester.pump();
    await tester.pump(const Duration(seconds: 11));
    await tester.pump();
    await tester.pumpAndSettle();
    expect(find.text('Koneksi timeout, silakan coba lagi'), findsOneWidget);
    response.complete(http.Response('', 500));
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      MyApp(client: MockClient((_) => throw http.ClientException('offline'))),
    );
    await submitPost(tester);
    expect(find.text('Terjadi kesalahan jaringan'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'respons terlambat setelah halaman ditutup tidak memanggil setState',
    (tester) async {
      final response = Completer<http.Response>();
      await tester.pumpWidget(
        MyApp(client: MockClient((_) => response.future)),
      );
      await submitPost(tester);
      await tester.pumpWidget(const SizedBox());
      response.complete(
        http.Response(
          jsonEncode({
            'id': 101,
            'userId': 1,
            'title': 'Andi',
            'body': 'Developer',
          }),
          201,
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
    },
  );

  test('create menerima hanya status 201, update/delete hanya 200', () async {
    for (final status in [200, 400, 500]) {
      final api = PostApi(
        client: MockClient((_) async => http.Response('{}', status)),
      );
      await expectLater(
        api.createPost('Andi', 'Developer'),
        throwsA(isA<HttpException>()),
      );
      api.dispose();
    }
    for (final status in [201, 204, 404, 500]) {
      final api = PostApi(
        client: MockClient((_) async => http.Response('{}', status)),
      );
      await expectLater(
        api.updatePost(101, 'Andi', 'Developer'),
        throwsA(isA<HttpException>()),
      );
      await expectLater(api.deletePost(101), throwsA(isA<HttpException>()));
      api.dispose();
    }
  });

  test(
    'update mempertahankan waktu asli dan delete memakai ID respons',
    () async {
      final post = samplePost();
      final requests = <http.Request>[];
      final api = PostApi(
        client: MockClient((request) async {
          requests.add(request);
          return http.Response(
            jsonEncode({'id': 1, 'userId': 1, 'title': 'Baru', 'body': 'Isi'}),
            200,
          );
        }),
      );
      final updated = await api.updatePost(
        post.id,
        'Baru',
        'Isi',
        createdAt: post.createdAt,
      );
      expect(updated.createdAt, post.createdAt);
      await api.deletePost(post.id);
      expect(requests.last.url.path, '/posts/101');
      api.dispose();
    },
  );
}
