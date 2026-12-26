package com.myarc.my_arc

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.net.Uri
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider

class MyArcFocusScheduleWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences
    ) {
        appWidgetIds.forEach { widgetId ->
            val views = RemoteViews(context.packageName, R.layout.my_arc_widget_focus_schedule).apply {
                val focusStatus = widgetData.getString("focus_status", "0m focused today") ?: "0m focused today"
                val nextEvent = widgetData.getString("next_event", "") ?: ""

                setTextViewText(R.id.widget_focus_status, focusStatus)
                setTextViewText(
                    R.id.widget_next_event,
                    if (nextEvent.isNotEmpty()) "📅 $nextEvent" else "📅 No events left today — tap for Calendar"
                )

                val openFocus = HomeWidgetLaunchIntent.getActivity(
                    context,
                    MainActivity::class.java,
                    Uri.parse("myarc://action/focus")
                )
                val openCalendar = HomeWidgetLaunchIntent.getActivity(
                    context,
                    MainActivity::class.java,
                    Uri.parse("myarc://action/calendar")
                )

                setOnClickPendingIntent(R.id.widget_focus_root, openFocus)
                setOnClickPendingIntent(R.id.widget_focus_start, openFocus)
                setOnClickPendingIntent(R.id.widget_next_event, openCalendar)
            }
            appWidgetManager.updateAppWidget(widgetId, views)
        }
    }
}
