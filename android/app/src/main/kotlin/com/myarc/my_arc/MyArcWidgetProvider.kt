package com.myarc.my_arc

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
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
                val arcPct = widgetData.getInt("arc_percent", 0)
                val prayers = widgetData.getInt("prayers_done", 0)
                val tasksDone = widgetData.getInt("tasks_done", 0)
                val highlight = widgetData.getString("top_highlight", "Open My Arc")

                setTextViewText(R.id.widget_arc_pct, "$arcPct%")
                setTextViewText(R.id.widget_stats, "Namaz $prayers/5  •  Done $tasksDone")
                setTextViewText(R.id.widget_highlight, highlight)

                val launchIntent = Intent(context, MainActivity::class.java)
                val pendingIntent = PendingIntent.getActivity(
                    context,
                    0,
                    launchIntent,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                )
                setOnClickPendingIntent(R.id.widget_root, pendingIntent)
            }
            appWidgetManager.updateAppWidget(widgetId, views)
        }
    }
}
