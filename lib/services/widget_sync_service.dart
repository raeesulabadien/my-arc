import 'package:flutter/foundation.dart';
import 'package:home_widget/home_widget.dart';

/// Pushes rich daily snapshots to ALL 6 native Android Home-Screen Widgets:
/// 1. MyArcWidgetProvider (4x2 Concise Daily View)
/// 2. MyArcTasksWidgetProvider (4x3 Tasks & Habits Checklist)
/// 3. MyArcMiniWidgetProvider (2x2 Daily Progress Ring)
/// 4. MyArcFocusScheduleWidgetProvider (4x2 Focus Timer & Calendar Agenda)
/// 5. MyArcNotesWidgetProvider (4x2 Pinned Notes & Thought Catcher)
/// 6. MyArcQuickBarWidgetProvider (4x1 Quick Capture Strip: +Task, +Note, Timer, Journal)
class WidgetSyncService {
  static const List<String> androidWidgetNames = [
    'MyArcWidgetProvider',
    'MyArcTasksWidgetProvider',
    'MyArcMiniWidgetProvider',
    'MyArcFocusScheduleWidgetProvider',
    'MyArcNotesWidgetProvider',
    'MyArcQuickBarWidgetProvider',
  ];

  static Future<void> updateHomeWidgets({
    required int arcPercent,
    required int prayersDone,
    required int tasksDone,
    required int tasksRemaining,
    required int focusMinutes,
    required String focusStatus,
    required String topHighlight,
    required List<String> topTasks,
    required String habitsSummary,
    required String nextEvent,
    required String pinnedNoteTitle,
    required String pinnedNoteSnippet,
    required int notesCount,
    int accentColorValue = 0xFF0284C7,
  }) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await Future.wait([
        HomeWidget.saveWidgetData<int>('accent_color', accentColorValue),
        HomeWidget.saveWidgetData<int>('arc_percent', arcPercent),
        HomeWidget.saveWidgetData<int>('prayers_done', prayersDone),
        HomeWidget.saveWidgetData<int>('tasks_done', tasksDone),
        HomeWidget.saveWidgetData<int>('tasks_remaining', tasksRemaining),
        HomeWidget.saveWidgetData<int>('focus_minutes', focusMinutes),
        HomeWidget.saveWidgetData<String>('focus_status', focusStatus),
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
        HomeWidget.saveWidgetData<String>(
          'task_4',
          topTasks.length > 3 ? topTasks[3] : '',
        ),
        HomeWidget.saveWidgetData<String>('habits_summary', habitsSummary),
        HomeWidget.saveWidgetData<String>('next_event', nextEvent),
        HomeWidget.saveWidgetData<String>('pinned_note_title', pinnedNoteTitle),
        HomeWidget.saveWidgetData<String>('pinned_note_snippet', pinnedNoteSnippet),
        HomeWidget.saveWidgetData<int>('notes_count', notesCount),
      ]);
      for (final name in androidWidgetNames) {
        try {
          await HomeWidget.updateWidget(androidName: name);
        } catch (_) {}
      }
    } catch (_) {}
  }
}
