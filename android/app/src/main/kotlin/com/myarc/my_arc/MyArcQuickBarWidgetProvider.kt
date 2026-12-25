package com.myarc.my_arc

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetProvider

class MyArcQuickBarWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences
    ) {
        appWidgetIds.forEach { widgetId ->
            val views = RemoteViews(context.packageName, R.layout.my_arc_widget_quickbar).apply {
                val arcPct = widgetData.getInt("arc_percent", 0).coerceIn(0, 100)
                val highlight = widgetData.getString("top_highlight", "All clear — stay in flow") ?: ""
                val nextEvent = widgetData.getString("next_event", "") ?: ""
                val tasksLeft = widgetData.getInt("tasks_remaining", 0)

                setTextViewText(R.id.widget_quick_pct, "$arcPct%")
                setTextViewText(R.id.widget_quick_title, highlight)
                setTextViewText(
                    R.id.widget_quick_sub,
                    if (nextEvent.isNotEmpty()) nextEvent else "$tasksLeft active today"
                )

                val launchIntent = Intent(context, MainActivity::class.java)
                val pendingIntent = PendingIntent.getActivity(
                    context,
                    103,
                    launchIntent,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                )
                setOnClickPendingIntent(R.id.widget_quick_root, pendingIntent)
                setOnClickPendingIntent(R.id.widget_quick_add, pendingIntent)
            }
            appWidgetManager.updateAppWidget(widgetId, views)
        }
    }
}
