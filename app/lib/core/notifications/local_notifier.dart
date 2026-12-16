import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

enum AndroidNotificationPermission { granted, denied, permanentlyDenied }

abstract class LocalNotificationService {
  Future<void> initialize();
  Future<AndroidNotificationPermission> checkPermission();
  Future<AndroidNotificationPermission> requestPermission();
  Future<void> showAlert({
    required int id,
    required String title,
    required String body,
  });
  Future<void> scheduleReminder({
    required int id,
    required String title,
    required String body,
    required DateTime scheduledAt,
  });
  Future<void> cancel(int id);
}

class AndroidLocalNotificationService implements LocalNotificationService {
  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  static const _channelId = 'ubtpay_alerts';
  static const _channelName = 'UBT Pay Alerts & Reminders';

  @override
  Future<void> initialize() async {
    if (_initialized) return;
    tz.initializeTimeZones();
    const androidSettings = AndroidInitializationSettings(
      '@mipmap/ic_launcher',
    );
    const settings = InitializationSettings(android: androidSettings);
    await _plugin.initialize(settings);
    _initialized = true;
  }

  @override
  Future<AndroidNotificationPermission> checkPermission() async {
    final status = await Permission.notification.status;
    if (status.isGranted) {
      return AndroidNotificationPermission.granted;
    }
    if (status.isPermanentlyDenied) {
      return AndroidNotificationPermission.permanentlyDenied;
    }
    return AndroidNotificationPermission.denied;
  }

  @override
  Future<AndroidNotificationPermission> requestPermission() async {
    final status = await Permission.notification.request();
    if (status.isGranted) {
      return AndroidNotificationPermission.granted;
    }
    if (status.isPermanentlyDenied) {
      return AndroidNotificationPermission.permanentlyDenied;
    }
    return AndroidNotificationPermission.denied;
  }

  @override
  Future<void> showAlert({
    required int id,
    required String title,
    required String body,
  }) async {
    await initialize();
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        _channelId,
        _channelName,
        importance: Importance.high,
        priority: Priority.high,
      ),
    );
    await _plugin.show(id, title, body, details);
  }

  @override
  Future<void> scheduleReminder({
    required int id,
    required String title,
    required String body,
    required DateTime scheduledAt,
  }) async {
    await initialize();
    final target = scheduledAt.isAfter(DateTime.now())
        ? scheduledAt
        : DateTime.now().add(const Duration(seconds: 5));
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        _channelId,
        _channelName,
        importance: Importance.defaultImportance,
        priority: Priority.defaultPriority,
      ),
    );
    await _plugin.zonedSchedule(
      id,
      title,
      body,
      tz.TZDateTime.from(target, tz.local),
      details,
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
    );
  }

  @override
  Future<void> cancel(int id) async {
    await initialize();
    await _plugin.cancel(id);
  }
}

class NoopLocalNotificationService implements LocalNotificationService {
  AndroidNotificationPermission status = AndroidNotificationPermission.denied;
  final List<String> shown = [];
  final List<String> scheduled = [];

  @override
  Future<void> initialize() async {}

  @override
  Future<AndroidNotificationPermission> checkPermission() async => status;

  @override
  Future<AndroidNotificationPermission> requestPermission() async {
    status = AndroidNotificationPermission.granted;
    return status;
  }

  @override
  Future<void> showAlert({
    required int id,
    required String title,
    required String body,
  }) async {
    shown.add('$title: $body');
  }

  @override
  Future<void> scheduleReminder({
    required int id,
    required String title,
    required String body,
    required DateTime scheduledAt,
  }) async {
    scheduled.add('$id:$title');
  }

  @override
  Future<void> cancel(int id) async {}
}
