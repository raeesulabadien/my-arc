import 'package:flutter/foundation.dart';
import 'package:home_widget/home_widget.dart';

/// Pushes lightweight daily snapshots to the native Android Home-Screen Widget
/// so Today's Arc %, Namaz count, and top Highlight stay live on your phone home screen.
class WidgetSyncService {
  static const String androidWidgetName = 'MyArcWidgetProvider';

  static Future<void> updateHomeWidget({
    required int arcPercent,
    required int prayersDone,
    required int tasksDone,
    required String topHighlight,
  }) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await HomeWidget.saveWidgetData<int>('arc_percent', arcPercent);
      await HomeWidget.saveWidgetData<int>('prayers_done', prayersDone);
      await HomeWidget.saveWidgetData<int>('tasks_done', tasksDone);
      await HomeWidget.saveWidgetData<String>(
        'top_highlight',
        topHighlight.isNotEmpty ? topHighlight : 'All clear — stay in flow',
      );
      await HomeWidget.updateWidget(androidName: androidWidgetName);
    } catch (_) {
      // Safe no-op if widget isn't pinned on home screen yet
    }
  }
}
