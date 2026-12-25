import 'package:flutter/foundation.dart';
import 'package:home_widget/home_widget.dart';

/// Pushes rich daily snapshots to ALL native Android Home-Screen Widgets
/// (4x2 Today Dashboard, 2x2 Mini Arc Ring, and 4x1 Quick Strip).
class WidgetSyncService {
  static const List<String> androidWidgetNames = [
    'MyArcWidgetProvider',
    'MyArcMiniWidgetProvider',
    'MyArcQuickBarWidgetProvider',
  ];

  static Future<void> updateHomeWidgets({
    required int arcPercent,
    required int prayersDone,
    required int tasksDone,
    required int tasksRemaining,
    required int focusMinutes,
    required String topHighlight,
    required List<String> topTasks,
    required String nextEvent,
  }) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await Future.wait([
        HomeWidget.saveWidgetData<int>('arc_percent', arcPercent),
        HomeWidget.saveWidgetData<int>('prayers_done', prayersDone),
        HomeWidget.saveWidgetData<int>('tasks_done', tasksDone),
        HomeWidget.saveWidgetData<int>('tasks_remaining', tasksRemaining),
        HomeWidget.saveWidgetData<int>('focus_minutes', focusMinutes),
        HomeWidget.saveWidgetData<String>(
          'top_highlight',
          topHighlight.isNotEmpty ? topHighlight : 'All clear — stay in flow',
        ),
        HomeWidget.saveWidgetData<String>(
          'task_1',
          topTasks.isNotEmpty ? topTasks[0] : '',
        ),
        HomeWidget.saveWidgetData<String>(
          'task_2',
          topTasks.length > 1 ? topTasks[1] : '',
        ),
        HomeWidget.saveWidgetData<String>(
          'task_3',
          topTasks.length > 2 ? topTasks[2] : '',
        ),
        HomeWidget.saveWidgetData<String>('next_event', nextEvent),
      ]);
      for (final name in androidWidgetNames) {
        try {
          await HomeWidget.updateWidget(androidName: name);
        } catch (_) {}
      }
    } catch (_) {
      // Safe no-op if no widget is pinned yet
    }
  }
}
