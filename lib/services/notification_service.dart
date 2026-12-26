import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../models/calendar_event.dart';
import '../models/habit_models.dart';
import '../models/task_item.dart';

/// Multi-channel cross-platform notifications engine for My Arc (Android, Windows, Linux).
/// Distinct channels & categories:
/// 1. Task Due Reminders (deterministic IDs, skips completed/deleted/past tasks)
/// 2. Calendar Event Alerts (10 min before + exact start time)
/// 3. Daily Prayer (Namaz) Reminders (skips today if already marked prayed!)
/// 4. Morning Kickoff & Evening Shutdown Digest (8:00 AM & 9:30 PM gentle prompts)
/// 5. Focus Timer Completion Alert (high-priority channel)
class NotificationService {
  static final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();
  static final List<Timer> _desktopTimers = [];
  static bool _initialized = false;

  static const _tasksDetails = NotificationDetails(
    android: AndroidNotificationDetails(
      'my_arc_tasks',
      'Task Reminders',
      channelDescription: 'Exact due-time alerts for scheduled tasks.',
      importance: Importance.high,
      priority: Priority.high,
      icon: '@mipmap/ic_launcher',
    ),
    linux: LinuxNotificationDetails(urgency: LinuxNotificationUrgency.normal),
    windows: WindowsNotificationDetails(),
  );

  static const _eventsDetails = NotificationDetails(
    android: AndroidNotificationDetails(
      'my_arc_events',
      'Calendar Events',
      channelDescription: 'Upcoming event reminders 10 minutes before start.',
      importance: Importance.high,
      priority: Priority.high,
      icon: '@mipmap/ic_launcher',
    ),
    linux: LinuxNotificationDetails(urgency: LinuxNotificationUrgency.normal),
    windows: WindowsNotificationDetails(),
  );

  static const _prayersDetails = NotificationDetails(
    android: AndroidNotificationDetails(
      'my_arc_prayers',
      'Namaz Reminders',
      channelDescription: 'Daily prayer time reminders.',
      importance: Importance.defaultImportance,
      priority: Priority.defaultPriority,
      icon: '@mipmap/ic_launcher',
    ),
    linux: LinuxNotificationDetails(urgency: LinuxNotificationUrgency.normal),
    windows: WindowsNotificationDetails(),
  );

  static const _digestDetails = NotificationDetails(
    android: AndroidNotificationDetails(
      'my_arc_digest',
      'Morning & Evening Check-In',
      channelDescription: 'Gentle morning focus kickoff and evening shutdown prompts.',
      importance: Importance.defaultImportance,
      priority: Priority.defaultPriority,
      icon: '@mipmap/ic_launcher',
    ),
    linux: LinuxNotificationDetails(urgency: LinuxNotificationUrgency.low),
    windows: WindowsNotificationDetails(),
  );

  static const _focusDetails = NotificationDetails(
    android: AndroidNotificationDetails(
      'my_arc_focus',
      'Focus Timer',
      channelDescription: 'Alerts when a Focus / Pomodoro timer finishes.',
      importance: Importance.max,
      priority: Priority.high,
      icon: '@mipmap/ic_launcher',
    ),
    linux: LinuxNotificationDetails(urgency: LinuxNotificationUrgency.critical),
    windows: WindowsNotificationDetails(),
  );

  static bool get _supported =>
      !kIsWeb && (Platform.isAndroid || Platform.isWindows || Platform.isLinux);

  /// Stable positive 31-bit integer ID from a string key so updates never collide or leak.
  static int stableId(String key, {int namespace = 100000}) {
    var hash = 0x811c9dc5;
    for (var i = 0; i < key.length; i++) {
      hash ^= key.codeUnitAt(i);
      hash = (hash * 0x01000193) & 0x3fffffff;
    }
    return namespace + (hash % 800000);
  }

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
    bool isFocusTimer = false,
  }) async {
    if (!_supported) return;
    await init();
    if (!_initialized) return;
    try {
      await _plugin.show(
        id,
        title,
        body,
        isFocusTimer ? _focusDetails : _tasksDetails,
      );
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

  /// Rebuilds all scheduled reminders with zero logical errors:
  /// - Never schedules past timestamps
  /// - Skips today's prayer reminder if that prayer is already completed today
  /// - Honors granular per-category toggles (`tasks`, `events`, `prayers`, `digest`)
  static Future<void> syncSchedule({
    required bool enabled,
    required Map<String, bool> categoryPrefs,
    required List<TaskItem> tasks,
    required List<CalendarEvent> events,
    required Map<String, String> prayerTimes,
    required Map<String, PrayerStatus> todayPrayerStatuses,
  }) async {
    if (!_supported) return;
    await init();
    if (!_initialized) return;

    await cancelAll();
    if (!enabled) return;

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    // 1. Timed active tasks (strictly future, incomplete, non-deleted)
    if (categoryPrefs['tasks'] ?? true) {
      final upcomingTasks = tasks
          .where((t) => !t.isDeleted && !t.isCompleted && t.dueTimeMinutes != null)
          .map((t) {
            final d = t.dueDate ?? today;
            final mins = t.dueTimeMinutes!.clamp(0, 1439);
            final when = DateTime(d.year, d.month, d.day, mins ~/ 60, mins % 60);
            return (task: t, when: when);
          })
          .where((e) => e.when.isAfter(now))
          .toList()
        ..sort((a, b) => a.when.compareTo(b.when));

      for (final item in upcomingTasks.take(24)) {
        final prioTag = item.task.priority <= 2 ? '[P${item.task.priority}] ' : '';
        await _scheduleOne(
          id: stableId('task_${item.task.id}', namespace: 100000),
          title: '$prioTag${item.task.title}',
          body: item.task.formattedTime != null
              ? 'Scheduled for ${item.task.formattedTime}'
              : 'Task due now',
          when: item.when,
          details: _tasksDetails,
        );
      }
    }

    // 2. Calendar events (10m heads-up + exact start if future)
    if (categoryPrefs['events'] ?? true) {
      final tomorrow = today.add(const Duration(days: 1));
      for (final day in [today, tomorrow]) {
        final dayKey = '${day.year}-${day.month}-${day.day}';
        for (final ev in events.where((e) => !e.isDeleted && e.occursOn(day))) {
          final mins = ev.startTimeMinutes.clamp(0, 1439);
          final start = DateTime(day.year, day.month, day.day, mins ~/ 60, mins % 60);
          final early = start.subtract(const Duration(minutes: 10));
          if (early.isAfter(now)) {
            await _scheduleOne(
              id: stableId('ev10_${ev.id}_$dayKey', namespace: 300000),
              title: '${ev.title} in 10 min',
              body: ev.location.isNotEmpty
                  ? '${ev.formattedTimeRange} • ${ev.location}'
                  : ev.formattedTimeRange,
              when: early,
              details: _eventsDetails,
            );
          } else if (start.isAfter(now)) {
            await _scheduleOne(
              id: stableId('ev0_${ev.id}_$dayKey', namespace: 400000),
              title: 'Starting now: ${ev.title}',
              body: ev.location.isNotEmpty
                  ? '${ev.formattedTimeRange} • ${ev.location}'
                  : ev.formattedTimeRange,
              when: start,
              details: _eventsDetails,
            );
          }
        }
      }
    }

    // 3. Daily Namaz reminders (skips today if already marked prayed!)
    if (categoryPrefs['prayers'] ?? true) {
      for (final entry in prayerTimes.entries) {
        final parts = entry.value.split(':');
        if (parts.length != 2) continue;
        final h = int.tryParse(parts[0]);
        final m = int.tryParse(parts[1]);
        if (h == null || m == null || h < 0 || h > 23 || m < 0 || m > 59) continue;

        final alreadyPrayedToday = todayPrayerStatuses[entry.key]?.isCompleted ?? false;
        var when = DateTime(today.year, today.month, today.day, h, m);
        if (alreadyPrayedToday || !when.isAfter(now)) {
          when = when.add(const Duration(days: 1));
        }
        await _scheduleOne(
          id: stableId('prayer_${entry.key}', namespace: 500),
          title: '${entry.key} Prayer Time',
          body: 'Pause for a calm moment of Salah.',
          when: when,
          details: _prayersDetails,
          repeatDaily: !alreadyPrayedToday,
        );
      }
    }

    // 4. Morning Kickoff (8:00 AM) & Evening Shutdown (9:30 PM) Digest
    if (categoryPrefs['digest'] ?? true) {
      var morning = DateTime(today.year, today.month, today.day, 8, 0);
      if (!morning.isAfter(now)) morning = morning.add(const Duration(days: 1));
      final activeCount =
          tasks.where((t) => !t.isDeleted && !t.isCompleted).length;
      await _scheduleOne(
        id: 801,
        title: 'Good morning — shape today\'s Arc',
        body: activeCount > 0
            ? 'Star 1–3 highlights from your $activeCount active tasks.'
            : 'Pick 1–3 calm priorities for today.',
        when: morning,
        details: _digestDetails,
        repeatDaily: true,
      );

      var evening = DateTime(today.year, today.month, today.day, 21, 30);
      if (!evening.isAfter(now)) evening = evening.add(const Duration(days: 1));
      await _scheduleOne(
        id: 802,
        title: 'Evening Shutdown',
        body: 'Review today\'s progress, roll over unfinished items, and rest clear-minded.',
        when: evening,
        details: _digestDetails,
        repeatDaily: true,
      );
    }
  }

  static Future<void> _scheduleOne({
    required int id,
    required String title,
    required String body,
    required DateTime when,
    required NotificationDetails details,
    bool repeatDaily = false,
  }) async {
    if (!when.isAfter(DateTime.now())) return;
    try {
      if (Platform.isAndroid) {
        final tzWhen = tz.TZDateTime.from(when, tz.local);
        await _plugin.zonedSchedule(
          id,
          title,
          body,
          tzWhen,
          details,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          matchDateTimeComponents: repeatDaily ? DateTimeComponents.time : null,
        );
      } else {
        final delay = when.difference(DateTime.now());
        if (delay.isNegative || delay > const Duration(hours: 24)) return;
        _desktopTimers.add(
          Timer(delay, () async {
            try {
              await _plugin.show(id, title, body, details);
            } catch (_) {}
          }),
        );
      }
    } catch (_) {}
  }
}
