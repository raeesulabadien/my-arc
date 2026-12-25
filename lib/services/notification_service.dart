import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../models/calendar_event.dart';
import '../models/task_item.dart';

/// Cross-platform timed notifications engine for My Arc (Android, Windows, Linux).
/// - Android: native OS scheduled notifications (survive app close & reboot).
/// - Windows & Linux: native OS desktop notifications via lightweight timers for upcoming items.
/// - Safe no-op in Web and headless unit/widget test environments.
class NotificationService {
  static final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();
  static final List<Timer> _desktopTimers = [];
  static bool _initialized = false;

  static const _androidChannel = AndroidNotificationDetails(
    'my_arc_reminders',
    'My Arc Reminders',
    channelDescription: 'Timed reminders for tasks, calendar events, prayers, and focus sessions.',
    importance: Importance.high,
    priority: Priority.high,
    icon: '@mipmap/ic_launcher',
  );

  static const _linuxDetails = LinuxNotificationDetails(
    urgency: LinuxNotificationUrgency.normal,
  );

  static const _windowsDetails = WindowsNotificationDetails();

  static const _details = NotificationDetails(
    android: _androidChannel,
    linux: _linuxDetails,
    windows: _windowsDetails,
  );

  static bool get _supported =>
      !kIsWeb && (Platform.isAndroid || Platform.isWindows || Platform.isLinux);

  static Future<void> init() async {
    if (_initialized || !_supported) return;
    try {
      tz_data.initializeTimeZones();
      _setLocalTimezoneFromOffset();

      const settings = InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        linux: LinuxInitializationSettings(defaultActionName: 'Open My Arc'),
        windows: WindowsInitializationSettings(
          appName: 'My Arc',
          appUserModelId: 'com.myarc.MyArc',
          guid: 'd4b0f3e1-9a14-4f2c-8c6a-5b2e8e9d4c11',
        ),
      );
      await _plugin.initialize(settings);
      _initialized = true;
    } catch (_) {
      // Safe fallback in headless tests or environments without notification daemon
    }
  }

  /// Matches device UTC offset cleanly without needing a native timezone plugin.
  static void _setLocalTimezoneFromOffset() {
    try {
      final offsetMs = DateTime.now().timeZoneOffset.inMilliseconds;
      for (final loc in tz.timeZoneDatabase.locations.values) {
        if (loc.currentTimeZone.offset == offsetMs) {
          tz.setLocalLocation(loc);
          return;
        }
      }
    } catch (_) {}
  }

  static Future<bool> requestPermissions() async {
    if (!_supported) return false;
    await init();
    if (!_initialized) return false;
    try {
      if (Platform.isAndroid) {
        final android = _plugin.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
        return (await android?.requestNotificationsPermission()) ?? true;
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  static Future<void> showNow({
    required int id,
    required String title,
    required String body,
  }) async {
    if (!_supported) return;
    await init();
    if (!_initialized) return;
    try {
      await _plugin.show(id, title, body, _details);
    } catch (_) {}
  }

  static void _clearDesktopTimers() {
    for (final t in _desktopTimers) {
      t.cancel();
    }
    _desktopTimers.clear();
  }

  static Future<void> cancelAll() async {
    _clearDesktopTimers();
    if (!_initialized) return;
    try {
      await _plugin.cancelAll();
    } catch (_) {}
  }

  /// Rebuilds scheduled reminders for timed tasks, upcoming events (10m before), and daily prayers.
  static Future<void> syncSchedule({
    required bool enabled,
    required List<TaskItem> tasks,
    required List<CalendarEvent> events,
    required Map<String, String> prayerTimes,
  }) async {
    if (!_supported) return;
    await init();
    if (!_initialized) return;

    await cancelAll();
    if (!enabled) return;

    final now = DateTime.now();
    var nextId = 1000;

    // 1. Timed active tasks (next 20 upcoming)
    final upcomingTasks = tasks
        .where((t) => !t.isDeleted && !t.isCompleted && t.dueTimeMinutes != null)
        .map((t) {
          final d = t.dueDate ?? now;
          final when = DateTime(
            d.year,
            d.month,
            d.day,
            t.dueTimeMinutes! ~/ 60,
            t.dueTimeMinutes! % 60,
          );
          return (task: t, when: when);
        })
        .where((e) => e.when.isAfter(now))
        .toList()
      ..sort((a, b) => a.when.compareTo(b.when));

    for (final item in upcomingTasks.take(20)) {
      await _scheduleOne(
        id: nextId++,
        title: item.task.title,
        body: item.task.formattedTime != null
            ? 'Due at ${item.task.formattedTime} • My Arc'
            : 'Task reminder • My Arc',
        when: item.when,
      );
    }

    // 2. Today & tomorrow calendar events (10 minutes before start)
    final today = DateTime(now.year, now.month, now.day);
    final tomorrow = today.add(const Duration(days: 1));
    for (final day in [today, tomorrow]) {
      for (final ev in events.where((e) => !e.isDeleted && e.occursOn(day))) {
        final start = DateTime(
          day.year,
          day.month,
          day.day,
          ev.startTimeMinutes ~/ 60,
          ev.startTimeMinutes % 60,
        );
        final remindAt = start.subtract(const Duration(minutes: 10));
        if (remindAt.isAfter(now)) {
          await _scheduleOne(
            id: nextId++,
            title: '${ev.title} in 10 min',
            body: ev.location.isNotEmpty
                ? '${ev.formattedTimeRange} • ${ev.location}'
                : ev.formattedTimeRange,
            when: remindAt,
          );
        }
      }
    }

    // 3. Daily Namaz reminders (IDs 500..509)
    var prayerId = 500;
    for (final entry in prayerTimes.entries) {
      final parts = entry.value.split(':');
      if (parts.length != 2) continue;
      final h = int.tryParse(parts[0]);
      final m = int.tryParse(parts[1]);
      if (h == null || m == null) continue;

      var when = DateTime(now.year, now.month, now.day, h, m);
      if (!when.isAfter(now)) {
        when = when.add(const Duration(days: 1));
      }
      await _scheduleOne(
        id: prayerId++,
        title: '${entry.key} Prayer Time',
        body: 'Pause for a peaceful moment of Salah.',
        when: when,
        repeatDaily: true,
      );
    }
  }

  static Future<void> _scheduleOne({
    required int id,
    required String title,
    required String body,
    required DateTime when,
    bool repeatDaily = false,
  }) async {
    try {
      if (Platform.isAndroid) {
        final tzWhen = tz.TZDateTime.from(when, tz.local);
        await _plugin.zonedSchedule(
          id,
          title,
          body,
          tzWhen,
          _details,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          matchDateTimeComponents: repeatDaily ? DateTimeComponents.time : null,
        );
      } else {
        // Desktop (Windows / Linux): schedule lightweight timer for items within 24h
        final delay = when.difference(DateTime.now());
        if (delay.isNegative || delay > const Duration(hours: 24)) return;
        _desktopTimers.add(
          Timer(delay, () => showNow(id: id, title: title, body: body)),
        );
      }
    } catch (_) {
      // Never crash the app if OS denies a scheduled alarm
    }
  }
}
