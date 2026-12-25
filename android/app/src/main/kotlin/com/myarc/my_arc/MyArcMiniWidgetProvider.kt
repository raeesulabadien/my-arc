package com.myarc.my_arc

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetProvider

class MyArcMiniWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences
    ) {
        appWidgetIds.forEach { widgetId ->
            val views = RemoteViews(context.packageName, R.layout.my_arc_widget_mini).apply {
                val arcPct = widgetData.getInt("arc_percent", 0).coerceIn(0, 100)
                val prayers = widgetData.getInt("prayers_done", 0)
                val tasksDone = widgetData.getInt("tasks_done", 0)
                val tasksLeft = widgetData.getInt("tasks_remaining", 0)
                val focusMins = widgetData.getInt("focus_minutes", 0)

                setTextViewText(R.id.widget_mini_pct, "$arcPct%")
                setProgressBar(R.id.widget_mini_progress, 100, arcPct, false)
                setTextViewText(R.id.widget_mini_tasks, "$tasksDone done · $tasksLeft left")
                setTextViewText(R.id.widget_mini_deen, "Namaz $prayers/5 · ${focusMins}m")

                val launchIntent = Intent(context, MainActivity::class.java)
                val pendingIntent = PendingIntent.getActivity(
                    context,
                    102,
                    launchIntent,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                )
                setOnClickPendingIntent(R.id.widget_mini_root, pendingIntent)
            }
            appWidgetManager.updateAppWidget(widgetId, views)
        }
    }
}
