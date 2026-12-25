package com.myarc.my_arc

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetProvider

class MyArcWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences
    ) {
        appWidgetIds.forEach { widgetId ->
            val views = RemoteViews(context.packageName, R.layout.my_arc_widget).apply {
                val arcPct = widgetData.getInt("arc_percent", 0).coerceIn(0, 100)
                val prayers = widgetData.getInt("prayers_done", 0)
                val tasksDone = widgetData.getInt("tasks_done", 0)
                val focusMins = widgetData.getInt("focus_minutes", 0)
                val highlight = widgetData.getString("top_highlight", "All clear — stay in flow") ?: ""
                val t1 = widgetData.getString("task_1", "") ?: ""
                val t2 = widgetData.getString("task_2", "") ?: ""
                val t3 = widgetData.getString("task_3", "") ?: ""

                setTextViewText(R.id.widget_arc_pct, "$arcPct%")
                setProgressBar(R.id.widget_progress, 100, arcPct, false)
                setTextViewText(
                    R.id.widget_task_1,
                    if (t1.isNotEmpty()) "• $t1" else "• $highlight"
                )
                if (t2.isNotEmpty()) {
                    setViewVisibility(R.id.widget_task_2, View.VISIBLE)
                    setTextViewText(R.id.widget_task_2, "• $t2")
                } else {
                    setViewVisibility(R.id.widget_task_2, View.GONE)
                }
                if (t3.isNotEmpty()) {
                    setViewVisibility(R.id.widget_task_3, View.VISIBLE)
                    setTextViewText(R.id.widget_task_3, "• $t3")
                } else {
                    setViewVisibility(R.id.widget_task_3, View.GONE)
                }
                setTextViewText(
                    R.id.widget_stats,
                    "Done $tasksDone  •  Namaz $prayers/5  •  Focus ${focusMins}m"
                )

                val launchIntent = Intent(context, MainActivity::class.java)
                val pendingIntent = PendingIntent.getActivity(
                    context,
                    101,
                    launchIntent,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                )
                setOnClickPendingIntent(R.id.widget_root, pendingIntent)
            }
            appWidgetManager.updateAppWidget(widgetId, views)
        }
    }
}
