package com.myarc.my_arc

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.net.Uri
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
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
                setTextViewText(R.id.widget_quick_pct, "$arcPct%")

                val openHome = HomeWidgetLaunchIntent.getActivity(
                    context,
                    MainActivity::class.java
                )
                val openQuickTask = HomeWidgetLaunchIntent.getActivity(
                    context,
                    MainActivity::class.java,
                    Uri.parse("myarc://action/quick_task")
                )
                val openQuickNote = HomeWidgetLaunchIntent.getActivity(
                    context,
                    MainActivity::class.java,
                    Uri.parse("myarc://action/quick_note")
                )
                val openFocus = HomeWidgetLaunchIntent.getActivity(
                    context,
                    MainActivity::class.java,
                    Uri.parse("myarc://action/focus")
                )
                val openJournal = HomeWidgetLaunchIntent.getActivity(
                    context,
                    MainActivity::class.java,
                    Uri.parse("myarc://action/journal")
                )

                setOnClickPendingIntent(R.id.widget_quick_pct, openHome)
                setOnClickPendingIntent(R.id.widget_btn_task, openQuickTask)
                setOnClickPendingIntent(R.id.widget_btn_note, openQuickNote)
                setOnClickPendingIntent(R.id.widget_btn_focus, openFocus)
                setOnClickPendingIntent(R.id.widget_btn_journal, openJournal)
            }
            appWidgetManager.updateAppWidget(widgetId, views)
        }
    }
}
