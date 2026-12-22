import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;
import '../models/app_models.dart';

class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  static const int dailyReminderId = 1001;
  static const int testNotificationId = 1002;
  static const String channelId = 'daily_operator_reminder';
  static const String channelName = 'Pengingat Log Kegiatan Harian';
  static const String channelDescription =
      'Pengingat harian sebelum jam pulang operator';

  static const String reminderTitle = 'Pengingat Log Kegiatan Harian';
  static const String reminderBody =
      'Sudah mendekati jam pulang. Jangan lupa centang kegiatan hari ini!';

  /// Set to true in widget tests to avoid hanging on platform channels.
  static bool disableForTests = false;

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  Future<void> init() async {
    if (_initialized || kIsWeb || disableForTests) {
      _initialized = true;
      return;
    }

    tz_data.initializeTimeZones();
    try {
      final tzInfo = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(tzInfo.identifier));
    } catch (_) {
      // Fallback to WIB (Asia/Jakarta) if device timezone lookup fails
      tz.setLocalLocation(tz.getLocation('Asia/Jakarta'));
    }

    const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
    const initSettings = InitializationSettings(android: androidSettings);
    await _plugin.initialize(initSettings);

    const channel = AndroidNotificationChannel(
      channelId,
      channelName,
      description: channelDescription,
      importance: Importance.high,
    );
    final androidPlugin = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    await androidPlugin?.createNotificationChannel(channel);

    _initialized = true;
  }

  Future<void> requestPermissions() async {
    if (kIsWeb || disableForTests) return;
    await init();
    final androidPlugin = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    if (androidPlugin == null) return;

    try {
      await androidPlugin.requestNotificationsPermission();
      await androidPlugin.requestExactAlarmsPermission();
    } catch (e) {
      debugPrint('Permission request error: $e');
    }
  }

  NotificationDetails _notificationDetails() {
    const androidDetails = AndroidNotificationDetails(
      channelId,
      channelName,
      channelDescription: channelDescription,
      importance: Importance.high,
      priority: Priority.high,
      icon: '@mipmap/ic_launcher',
    );
    return const NotificationDetails(android: androidDetails);
  }

  /// Computes the next scheduled TZDateTime.
  /// If [submittedToday] is true, skips today's reminder and schedules for tomorrow.
  tz.TZDateTime computeNextReminderDate({
    required int hour,
    required int minute,
    required bool submittedToday,
    tz.TZDateTime? nowOverride,
  }) {
    final now = nowOverride ?? tz.TZDateTime.now(tz.local);
    var scheduled = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      hour,
      minute,
    );

    if (submittedToday || !scheduled.isAfter(now)) {
      scheduled = scheduled.add(const Duration(days: 1));
    }
    return scheduled;
  }

  Future<void> syncDailyReminder({
    required ReminderSettings settings,
    required bool submittedToday,
  }) async {
    if (kIsWeb || disableForTests) return;
    await init();
    await _plugin.cancel(dailyReminderId);

    if (!settings.enabled) return;

    final scheduledDate = computeNextReminderDate(
      hour: settings.hour,
      minute: settings.minute,
      submittedToday: submittedToday,
    );

    try {
      await _plugin.zonedSchedule(
        dailyReminderId,
        reminderTitle,
        reminderBody,
        scheduledDate,
        _notificationDetails(),
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.time,
      );
    } catch (_) {
      // Fallback if exact alarms are not permitted on this device
      await _plugin.zonedSchedule(
        dailyReminderId,
        reminderTitle,
        reminderBody,
        scheduledDate,
        _notificationDetails(),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.time,
      );
    }
  }

  Future<void> showTestNotification() async {
    if (kIsWeb) return;
    await init();
    await _plugin.show(
      testNotificationId,
      reminderTitle,
      reminderBody,
      _notificationDetails(),
    );
  }
}
