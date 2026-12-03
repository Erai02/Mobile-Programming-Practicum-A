import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../models/anime_model.dart';

abstract interface class ReminderPlatform {
  Future<void> initialize();
  Future<bool> requestPermission();
  Future<Set<int>> pendingIds();
  Future<void> schedule({
    required int id,
    required String title,
    required String body,
    required DateTime at,
  });
  Future<void> cancel(int id);
}

class ReminderService {
  ReminderService({ReminderPlatform? platform})
    : _platform = platform ?? LocalNotificationPlatform();

  final ReminderPlatform _platform;

  Future<void> initialize() => _platform.initialize();

  Future<bool> hasReminder(AnimeModel anime) async {
    await initialize();
    return (await _platform.pendingIds()).contains(anime.id);
  }

  Future<void> scheduleAnimeReminder(AnimeModel anime, DateTime at) async {
    if (!at.isAfter(DateTime.now())) {
      throw ArgumentError.value(
        at,
        'at',
        'Waktu pengingat harus di masa depan.',
      );
    }
    await initialize();
    final allowed = await _platform.requestPermission();
    if (!allowed) {
      throw StateError('Izin notifikasi belum diberikan.');
    }
    if (!at.isAfter(DateTime.now())) {
      throw ArgumentError.value(
        at,
        'at',
        'Waktu pengingat harus di masa depan.',
      );
    }
    await _platform.schedule(
      id: anime.id,
      title: 'Pengingat anime',
      body: '${anime.title} ada di jadwal tontonanmu.',
      at: at,
    );
  }

  Future<void> cancelAnimeReminder(AnimeModel anime) async {
    await initialize();
    await _platform.cancel(anime.id);
  }
}

class LocalNotificationPlatform implements ReminderPlatform {
  LocalNotificationPlatform({FlutterLocalNotificationsPlugin? plugin})
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;

  static bool get _isSupported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.macOS ||
          defaultTargetPlatform == TargetPlatform.windows);

  static void _checkSupported() {
    if (!_isSupported) {
      throw UnsupportedError('Pengingat tidak didukung di platform ini.');
    }
  }

  @override
  Future<void> initialize() async {
    _checkSupported();
    tz_data.initializeTimeZones();
    const settings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      ),
      macOS: DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      ),
      windows: WindowsInitializationSettings(
        appName: 'AniList Mini',
        appUserModelId: 'com.example.anilist_mini',
        guid: 'd49b0314-ee7a-4626-bf79-97cdb8a991bb',
      ),
    );
    await _plugin.initialize(settings: settings);
  }

  @override
  Future<bool> requestPermission() async {
    _checkSupported();
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (android != null) {
      return await android.requestNotificationsPermission() ?? false;
    }
    final ios = _plugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >();
    if (ios != null) {
      return await ios.requestPermissions(
            alert: true,
            badge: true,
            sound: true,
          ) ??
          false;
    }
    final macOS = _plugin
        .resolvePlatformSpecificImplementation<
          MacOSFlutterLocalNotificationsPlugin
        >();
    if (macOS != null) {
      return await macOS.requestPermissions(
            alert: true,
            badge: true,
            sound: true,
          ) ??
          false;
    }
    return true;
  }

  @override
  Future<Set<int>> pendingIds() async {
    _checkSupported();
    final pending = await _plugin.pendingNotificationRequests();
    return pending.map((request) => request.id).toSet();
  }

  @override
  Future<void> schedule({
    required int id,
    required String title,
    required String body,
    required DateTime at,
  }) async {
    _checkSupported();
    final details = const NotificationDetails(
      android: AndroidNotificationDetails(
        'anime_reminders',
        'Pengingat anime',
        channelDescription: 'Pengingat jadwal menonton anime',
        importance: Importance.high,
        priority: Priority.high,
      ),
      iOS: DarwinNotificationDetails(),
      macOS: DarwinNotificationDetails(),
      windows: WindowsNotificationDetails(),
    );
    await _plugin.zonedSchedule(
      id: id,
      title: title,
      body: body,
      scheduledDate: tz.TZDateTime.from(at.toUtc(), tz.UTC),
      notificationDetails: details,
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
    );
  }

  @override
  Future<void> cancel(int id) async {
    _checkSupported();
    await _plugin.cancel(id: id);
  }
}
