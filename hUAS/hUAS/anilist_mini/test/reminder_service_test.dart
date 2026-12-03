import 'package:anilist_mini/models/anime_model.dart';
import 'package:anilist_mini/services/reminder_service.dart';
import 'package:flutter_test/flutter_test.dart';

const anime = AnimeModel(
  id: 20,
  title: 'Naruto',
  imageUrl: '',
  score: 8,
  episodes: 220,
  synopsis: '',
  status: 'Finished Airing',
  genres: ['Action'],
  type: 'TV',
  year: 2002,
);

class FakeReminderPlatform implements ReminderPlatform {
  DateTime? scheduledAt;
  int? scheduledId;
  bool permissionRequested = false;
  bool initialized = false;
  bool permissionGranted = true;
  Future<void> Function()? onPermissionRequested;
  int? cancelledId;
  final ids = <int>{};
  bool queryBeforeInitialize = false;

  @override
  Future<Set<int>> pendingIds() async {
    queryBeforeInitialize = !initialized;
    return ids;
  }

  @override
  Future<void> initialize() async {
    initialized = true;
  }

  @override
  Future<bool> requestPermission() async {
    permissionRequested = true;
    await onPermissionRequested?.call();
    return permissionGranted;
  }

  @override
  Future<void> schedule({
    required int id,
    required String title,
    required String body,
    required DateTime at,
  }) async {
    scheduledId = id;
    scheduledAt = at;
  }

  @override
  Future<void> cancel(int id) async {
    cancelledId = id;
  }
}

void main() {
  test('schedules a user-selected anime reminder after permission', () async {
    final platform = FakeReminderPlatform();
    final service = ReminderService(platform: platform);
    final at = DateTime.now().add(const Duration(hours: 2));

    await service.scheduleAnimeReminder(anime, at);

    expect(platform.permissionRequested, isTrue);
    expect(platform.scheduledId, anime.id);
    expect(platform.scheduledAt, at);
  });

  test('rejects reminders scheduled in the past', () async {
    final service = ReminderService(platform: FakeReminderPlatform());
    expect(
      () => service.scheduleAnimeReminder(
        anime,
        DateTime.now().subtract(const Duration(minutes: 1)),
      ),
      throwsArgumentError,
    );
  });

  test('initializes before requesting permission', () async {
    final platform = FakeReminderPlatform();
    await ReminderService(platform: platform).scheduleAnimeReminder(
      anime,
      DateTime.now().add(const Duration(hours: 1)),
    );
    expect(platform.initialized, isTrue);
  });

  test('reports denied permission without scheduling', () async {
    final platform = FakeReminderPlatform()..permissionGranted = false;
    final service = ReminderService(platform: platform);
    expect(
      service.scheduleAnimeReminder(
        anime,
        DateTime.now().add(const Duration(hours: 1)),
      ),
      throwsStateError,
    );
    expect(platform.scheduledId, isNull);
  });

  test('rechecks the selected time after requesting permission', () async {
    final platform = FakeReminderPlatform()
      ..onPermissionRequested = () =>
          Future<void>.delayed(const Duration(milliseconds: 30));
    final service = ReminderService(platform: platform);
    expect(
      service.scheduleAnimeReminder(
        anime,
        DateTime.now().add(const Duration(milliseconds: 10)),
      ),
      throwsArgumentError,
    );
    expect(platform.scheduledId, isNull);
  });

  test('cancels a reminder by anime id', () async {
    final platform = FakeReminderPlatform();
    await ReminderService(platform: platform).cancelAnimeReminder(anime);
    expect(platform.cancelledId, anime.id);
  });

  test('hasReminder initializes before querying pending ids', () async {
    final platform = FakeReminderPlatform()..ids.add(anime.id);
    final service = ReminderService(platform: platform);
    expect(await service.hasReminder(anime), isTrue);
    expect(platform.initialized, isTrue);
    expect(platform.queryBeforeInitialize, isFalse);
  });
}
