import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import '../models/app_settings.dart';

class ReminderService {
  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  Future<void> init() async {
    if (_initialized) return;
    tz.initializeTimeZones();
    try {
      tz.setLocalLocation(tz.getLocation('Asia/Shanghai'));
    } catch (_) {}

    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const settings = InitializationSettings(android: androidInit);
    await _plugin.initialize(settings);

    final androidPlugin = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    await androidPlugin?.requestNotificationsPermission();
    _initialized = true;
  }

  /// Schedules 1..3 daily reminders evenly between startHour and endHour.
  /// If [studiedToday] is true and smartStop is enabled, skips today's remaining slots.
  Future<void> syncReminders(
    AppSettings settings, {
    required bool studiedToday,
    required int currentStreak,
  }) async {
    try {
      await init();
      await _plugin.cancelAll();
      if (!settings.reminderEnabled) return;

      final start = settings.reminderStartHour.clamp(6, 22);
      final end = settings.reminderEndHour.clamp(start + 1, 23);
      final count = settings.reminderCount.clamp(1, 3);

      final hours = <int>[];
      if (count == 1) {
        hours.add(((start + end) / 2).round().clamp(start, end));
      } else {
        final span = end - start;
        for (int i = 0; i < count; i++) {
          final h = (start + (span * i / (count - 1))).round().clamp(start, end);
          if (!hours.contains(h)) hours.add(h);
        }
      }

      final now = tz.TZDateTime.now(tz.local);
      final body = currentStreak > 0
          ? '🔥 你的 $currentStreak 天连胜正在等你！花 10 分钟刷一节「开口说」保住连胜吧！'
          : '🐼 小熊猫喊你学英语啦！每天 1 小节，轻松养成开口习惯～';

      const details = NotificationDetails(
        android: AndroidNotificationDetails(
          'echopop_daily_reminder',
          '每日学习提醒',
          channelDescription: '每天按你设定的时间提醒打卡学英语',
          importance: Importance.high,
          priority: Priority.high,
        ),
      );

      for (int i = 0; i < hours.length; i++) {
        var scheduled = tz.TZDateTime(
          tz.local,
          now.year,
          now.month,
          now.day,
          hours[i],
          0,
        );
        // Skip today if time already passed OR user already studied today with smartStop
        if (scheduled.isBefore(now) || (studiedToday && settings.reminderSmartStop)) {
          scheduled = scheduled.add(const Duration(days: 1));
        }

        await _plugin.zonedSchedule(
          100 + i,
          '开口说 EchoPop 提醒',
          body,
          scheduled,
          details,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          uiLocalNotificationDateInterpretation:
              UILocalNotificationDateInterpretation.absoluteTime,
          matchDateTimeComponents: DateTimeComponents.time,
        );
      }
    } catch (_) {
      // Never crash the app if OS restricts background alarms
    }
  }
}
