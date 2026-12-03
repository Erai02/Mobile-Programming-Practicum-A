// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:flutter_crud_api/main.dart';

void main() {
  testWidgets('membuat, memperbarui, dan menghapus post melalui UI', (
    tester,
  ) async {
    final requests = <http.Request>[];
    final client = MockClient((request) async {
      requests.add(request);
      if (request.method == 'POST') {
        return http.Response(
          jsonEncode({
            'id': 101,
            'userId': 1,
            'title': 'Andi',
            'body': 'Developer',
          }),
          201,
        );
      }
      if (request.method == 'PUT') {
        return http.Response(
          jsonEncode({
            'id': 1,
            'userId': 1,
            'title': 'Budi',
            'body': 'Engineer',
          }),
          200,
        );
      }
      if (request.method == 'DELETE') return http.Response('', 200);
      return http.Response('Tidak ditemukan', 404);
    });
    await tester.pumpWidget(MyApp(client: client));
    expect(find.text('Demo CRUD client-server di Flutter'), findsOneWidget);
    await tester.tap(find.byTooltip('Tambah Post'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('titleField')), 'Andi');
    await tester.enterText(find.byKey(const Key('bodyField')), 'Developer');
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    expect(requests.single.method, 'POST');
    expect(
      requests.single.url.toString(),
      'https://jsonplaceholder.typicode.com/posts',
    );
    expect(jsonDecode(requests.single.body), {
      'title': 'Andi',
      'body': 'Developer',
      'userId': 1,
    });
    expect(find.text('ID: 101'), findsOneWidget);
    expect(find.text('User ID: 1'), findsOneWidget);
    expect(find.text('Andi'), findsOneWidget);
    expect(find.text('Developer'), findsOneWidget);
    expect(find.textContaining('WIB'), findsOneWidget);
    await tester.tap(find.byType(PopupMenuButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Update'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('titleField')), 'Budi');
    await tester.enterText(find.byKey(const Key('bodyField')), 'Engineer');
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    expect(requests[1].method, 'PUT');
    expect(
      requests[1].url.toString(),
      'https://jsonplaceholder.typicode.com/posts/1',
    );
    expect(jsonDecode(requests[1].body), {
      'id': 1,
      'title': 'Budi',
      'body': 'Engineer',
      'userId': 1,
    });
    expect(find.text('Post berhasil diperbarui'), findsOneWidget);
    expect(find.text('Budi'), findsOneWidget);
    await tester.tap(find.byType(PopupMenuButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(find.text('Konfirmasi Hapus'), findsOneWidget);
    expect(
      find.text('Apakah Anda yakin ingin menghapus post ini?'),
      findsOneWidget,
    );
    await tester.tap(find.text('Hapus'));
    await tester.pumpAndSettle();
    expect(requests[2].method, 'DELETE');
    expect(
      requests[2].url.toString(),
      'https://jsonplaceholder.typicode.com/posts/1',
    );
    expect(find.text('Post berhasil dihapus'), findsOneWidget);
    expect(find.text('ID: 101'), findsNothing);
  });

  testWidgets('menolak input kosong dan menampilkan kesalahan HTTP', (
    tester,
  ) async {
    final client = MockClient((request) async => http.Response('Gagal', 500));
    await tester.pumpWidget(MyApp(client: client));
    await tester.tap(find.byTooltip('Tambah Post'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Simpan'));
    await tester.pump();
    expect(find.text('Nama dan pekerjaan wajib diisi'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('titleField')), 'Andi');
    await tester.enterText(find.byKey(const Key('bodyField')), 'Developer');
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    expect(find.text('Gagal membuat post (HTTP 500)'), findsOneWidget);
    expect(find.text('ID: 101'), findsNothing);
  });

  test('Post memelihara createdAt saat diperbarui', () {
    final createdAt = DateTime(2026, 11, 9, 10);
    final post = Post(
      id: 101,
      userId: 1,
      title: 'Awal',
      body: 'Isi',
      createdAt: createdAt,
    );
    final changed = post.copyWith(id: 1, title: 'Baru', body: 'Isi baru');
    expect(changed.id, 1);
    expect(changed.createdAt, createdAt);
    expect(changed.title, 'Baru');
  });
}
