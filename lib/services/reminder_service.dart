import 'dart:io';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import '../models/app_settings.dart';

class ReminderService {
  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  /// Resolves the device's REAL local timezone (works anywhere in the world,
  /// never hardcoded to Beijing time!).
  void _configureDeviceLocalTimezone() {
    tz.initializeTimeZones();
    try {
      final deviceOffsetMs = DateTime.now().timeZoneOffset.inMilliseconds;
      // Match a real IANA zone with identical current UTC offset
      for (final entry in tz.timeZoneDatabase.locations.entries) {
        final loc = entry.value;
        final currentOffset = loc.currentTimeZone.offset;
        if (currentOffset == deviceOffsetMs &&
            !entry.key.startsWith('Etc/') &&
            entry.key.contains('/')) {
          tz.setLocalLocation(loc);
          return;
        }
      }
      // Fallback: Etc/GMT±N (note POSIX sign inversion in Etc/GMT)
      final offsetHours = (deviceOffsetMs / 3600000).round();
      final sign = offsetHours >= 0 ? '-' : '+';
      final etcName =
          offsetHours == 0 ? 'UTC' : 'Etc/GMT$sign${offsetHours.abs()}';
      tz.setLocalLocation(tz.getLocation(etcName));
    } catch (_) {
      try {
        tz.setLocalLocation(tz.UTC);
      } catch (_) {}
    }
  }

  Future<void> init() async {
    if (_initialized) return;
    _configureDeviceLocalTimezone();

    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const darwinInit = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );
    const settings = InitializationSettings(
      android: androidInit,
      iOS: darwinInit,
      macOS: darwinInit,
    );
    await _plugin.initialize(settings);

    if (Platform.isAndroid) {
      final androidPlugin = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      await androidPlugin?.requestNotificationsPermission();
      try {
        await androidPlugin?.requestExactAlarmsPermission();
      } catch (_) {}
    } else if (Platform.isIOS) {
      final iosPlugin = _plugin.resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin>();
      await iosPlugin?.requestPermissions(
        alert: true,
        badge: true,
        sound: true,
      );
    }

    _initialized = true;
  }

  NotificationDetails _buildDetails() {
    return const NotificationDetails(
      android: AndroidNotificationDetails(
        'echopop_daily_reminder_v2',
        '每日学习打卡提醒',
        channelDescription: '每天按你设定的本地时间准时提醒打卡学英语',
        importance: Importance.max,
        priority: Priority.max,
        playSound: true,
        enableVibration: true,
        visibility: NotificationVisibility.public,
      ),
      iOS: DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
        presentBanner: true,
        presentList: true,
      ),
    );
  }

  /// Sends a real OS notification in 5 seconds so the user can immediately verify
  /// banners & sound on both Android Tablet and iPhone!
  Future<String> scheduleTestReminderIn5Seconds() async {
    try {
      await init();
      final now = tz.TZDateTime.now(tz.local);
      final target = now.add(const Duration(seconds: 5));
      final details = _buildDetails();

      try {
        await _plugin.zonedSchedule(
          999,
          '🐼 开口说提醒测试成功！',
          '看到这条弹窗就说明提醒通道已完全打通！每天到点都会准时喊你开口学英语～',
          target,
          details,
          androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
          uiLocalNotificationDateInterpretation:
              UILocalNotificationDateInterpretation.absoluteTime,
        );
      } catch (_) {
        await _plugin.zonedSchedule(
          999,
          '🐼 开口说提醒测试成功！',
          '看到这条弹窗就说明提醒通道已完全打通！',
          target,
          details,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          uiLocalNotificationDateInterpretation:
              UILocalNotificationDateInterpretation.absoluteTime,
        );
      }
      return '✅ 已预约 5 秒后弹窗测试！请现在切回桌面或锁屏等待 5 秒查看通知横幅（当前匹配本地时区：${tz.local.name}）';
    } catch (e) {
      return '⚠️ 测试提醒触发异常：$e（请检查系统通知与精确闹钟权限）';
    }
  }

  /// Schedules 1..3 daily reminders evenly between startHour and endHour
  /// for the next 7 days in the device's REAL local timezone (exact dates,
  /// NEVER using DateTimeComponents.time which ignored day-skipping!).
  ///
  /// Bug fix (V6.0):
  /// - If [isAppInForeground] is true (user is actively studying inside the app),
  ///   NEVER schedule any slot for today so alerts never interrupt active study.
  /// - If [studiedToday] is true and smartStop is enabled (or daily goal met),
  ///   skip ALL remaining slots today and schedule starting tomorrow.
  Future<void> syncReminders(
    AppSettings settings, {
    required bool studiedToday,
    required int currentStreak,
    bool isAppInForeground = false,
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
          ? '🔥 你的 $currentStreak 天连续学习打卡正在等你！打开「开口说」完成今日目标吧！'
          : '🐼 小熊猫喊你学英语啦！每天按计划打卡，轻松养成开口习惯～';

      final details = _buildDetails();
      final skipToday =
          isAppInForeground || (studiedToday && settings.reminderSmartStop);
      final startDayOffset = skipToday ? 1 : 0;

      int notifId = 100;
      for (int dayOffset = startDayOffset; dayOffset < 7; dayOffset++) {
        final dayDate = now.add(Duration(days: dayOffset));
        for (int i = 0; i < hours.length; i++) {
          final scheduled = tz.TZDateTime(
            tz.local,
            dayDate.year,
            dayDate.month,
            dayDate.day,
            hours[i],
            0,
          );
          if (!scheduled.isAfter(now)) continue;

          try {
            await _plugin.zonedSchedule(
              notifId++,
              '开口说 EchoPop 打卡提醒',
              body,
              scheduled,
              details,
              androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
              uiLocalNotificationDateInterpretation:
                  UILocalNotificationDateInterpretation.absoluteTime,
            );
          } catch (_) {
            await _plugin.zonedSchedule(
              notifId++,
              '开口说 EchoPop 打卡提醒',
              body,
              scheduled,
              details,
              androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
              uiLocalNotificationDateInterpretation:
                  UILocalNotificationDateInterpretation.absoluteTime,
            );
          }
        }
      }
    } catch (_) {
      // Never crash the app if OS restricts background alarms
    }
  }
}
