import 'package:anilist_mini/models/anime_filter.dart';
import 'package:anilist_mini/services/anime_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class TrackingClient extends http.BaseClient {
  bool closed = false;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) =>
      throw UnimplementedError();

  @override
  void close() {
    closed = true;
    super.close();
  }
}

void main() {
  test('close releases an owned HTTP client', () {
    final client = TrackingClient();
    final service = http.runWithClient(() => AnimeService(), () => client);
    service.close();
    expect(client.closed, isTrue);
  });

  test('close does not release a caller-owned HTTP client', () {
    final client = TrackingClient();
    final service = AnimeService(client: client);
    service.close();
    expect(client.closed, isFalse);
  });
  test('invalid page and recommendation IDs never send a request', () async {
    var requests = 0;
    final service = AnimeService(
      client: MockClient((_) async {
        requests++;
        return http.Response('{"data":[]}', 200);
      }),
      requestInterval: Duration.zero,
    );
    for (final page in [0, -1, 20001]) {
      await expectLater(
        service.fetchAnimePage(page: page),
        throwsA(isA<AnimeException>()),
      );
    }
    for (final id in [0, -1]) {
      await expectLater(
        service.fetchRecommendations(id),
        throwsA(isA<AnimeException>()),
      );
    }
    expect(requests, 0);
  });

  test(
    'malformed pagination flag is not silently treated as a last page',
    () async {
      final service = AnimeService(
        client: MockClient(
          (_) async => http.Response(
            '{"data":[],"pagination":{"has_next_page":"true"}}',
            200,
          ),
        ),
        requestInterval: Duration.zero,
      );
      await expectLater(
        service.fetchAnimePage(),
        throwsA(isA<AnimeException>()),
      );
    },
  );

  for (final body in ['invalid', '{}', '{"data":null}', '{"data":[null]}']) {
    test('page and recommendations reject malformed envelope: $body', () async {
      final service = AnimeService(
        client: MockClient((_) async => http.Response(body, 200)),
        requestInterval: Duration.zero,
      );
      await expectLater(
        service.fetchAnimePage(),
        throwsA(isA<AnimeException>()),
      );
      await expectLater(
        service.fetchRecommendations(1),
        throwsA(isA<AnimeException>()),
      );
    });
  }

  test('blank query is omitted and empty recommendations are valid', () async {
    final service = AnimeService(
      client: MockClient((request) async {
        if (request.url.path == '/v1/anime') {
          expect(request.url.queryParameters, {'page': '1', 'limit': '25'});
        }
        return http.Response('{"data":[]}', 200);
      }),
      requestInterval: Duration.zero,
    );
    expect((await service.fetchAnimePage(query: '  ')).items, isEmpty);
    expect(await service.fetchRecommendations(1), isEmpty);
  });

  test(
    'anime page sends query, filter and page and reads pagination',
    () async {
      final service = AnimeService(
        client: MockClient((request) async {
          expect(request.url.host, 'api.tenrai.org');
          expect(request.url.path, '/v1/anime');
          expect(request.url.queryParameters, {
            'q': 'fullmetal',
            'type': 'tv',
            'status': 'complete',
            'genres': '1',
            'start_date': '2020-01-01',
            'end_date': '2020-12-31',
            'order_by': 'score',
            'sort': 'desc',
            'page': '3',
            'limit': '25',
          });
          return http.Response(
            '{"pagination":{"has_next_page":true},"data":[{"mal_id":1,"title":"Page result"}]}',
            200,
          );
        }),
        requestInterval: Duration.zero,
      );

      final page = await service.fetchAnimePage(
        query: ' fullmetal ',
        page: 3,
        filter: const AnimeFilter(
          type: 'TV',
          status: 'Finished Airing',
          genre: 'Action',
          year: 2020,
          orderBy: AnimeOrderBy.score,
          descending: true,
        ),
      );

      expect(page.page, 3);
      expect(page.hasNextPage, isTrue);
      expect(page.items.single.title, 'Page result');
    },
  );

  test(
    'anime page without next-page metadata reports no further page',
    () async {
      final service = AnimeService(
        client: MockClient(
          (_) async =>
              http.Response('{"data":[{"mal_id":2,"title":"Last page"}]}', 200),
        ),
        requestInterval: Duration.zero,
      );

      final page = await service.fetchAnimePage(page: 2);
      expect(page.page, 2);
      expect(page.hasNextPage, isFalse);
    },
  );

  test('top anime page uses the ranked top endpoint and pagination', () async {
    final service = AnimeService(
      client: MockClient((request) async {
        expect(request.url.path, '/v1/top/anime');
        expect(request.url.queryParameters, {'page': '2', 'limit': '25'});
        return http.Response(
          '{"pagination":{"has_next_page":true},"data":[{"mal_id":1,"title":"Ranked"}]}',
          200,
        );
      }),
      requestInterval: Duration.zero,
    );

    final page = await service.fetchTopAnimePage(page: 2);

    expect(page.page, 2);
    expect(page.hasNextPage, isTrue);
    expect(page.items.single.title, 'Ranked');
  });

  test('anime recommendations unwrap each recommended entry', () async {
    final service = AnimeService(
      client: MockClient((request) async {
        expect(request.url.path, '/v1/anime/5114/recommendations');
        return http.Response(
          '{"data":[{"entry":{"mal_id":11061,"title":"Hunter x Hunter (2011)"},"votes":81}]}',
          200,
        );
      }),
      requestInterval: Duration.zero,
    );

    final recommendations = await service.fetchRecommendations(5114);
    expect(recommendations.single.id, 11061);
    expect(recommendations.single.title, 'Hunter x Hunter (2011)');
  });
}
