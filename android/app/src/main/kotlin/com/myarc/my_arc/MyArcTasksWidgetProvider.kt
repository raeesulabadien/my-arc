package com.myarc.my_arc

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.net.Uri
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider

class MyArcTasksWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences
    ) {
        appWidgetIds.forEach { widgetId ->
            val views = RemoteViews(context.packageName, R.layout.my_arc_widget_tasks).apply {
                val highlight = widgetData.getString("top_highlight", "All clear — stay in flow") ?: ""
                val t1 = widgetData.getString("task_1", "") ?: ""
                val t2 = widgetData.getString("task_2", "") ?: ""
                val t3 = widgetData.getString("task_3", "") ?: ""
                val t4 = widgetData.getString("task_4", "") ?: ""
                val habits = widgetData.getString("habits_summary", "Daily habits ready") ?: ""
                val prayers = widgetData.getInt("prayers_done", 0)

                setTextViewText(
                    R.id.widget_tasks_1,
                    if (t1.isNotEmpty()) "○ $t1" else "✓ $highlight"
                )
                bindRow(this, R.id.widget_tasks_2, t2)
                bindRow(this, R.id.widget_tasks_3, t3)
                bindRow(this, R.id.widget_tasks_4, t4)
                setTextViewText(R.id.widget_habits_line, "$habits  •  Namaz $prayers/5")

                setOnClickPendingIntent(
                    R.id.widget_tasks_root,
                    HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java)
                )
                setOnClickPendingIntent(
                    R.id.widget_tasks_add,
                    HomeWidgetLaunchIntent.getActivity(
                        context,
                        MainActivity::class.java,
                        Uri.parse("myarc://action/quick_task")
                    )
                )
                setOnClickPendingIntent(
                    R.id.widget_habits_line,
                    HomeWidgetLaunchIntent.getActivity(
                        context,
                        MainActivity::class.java,
                        Uri.parse("myarc://action/habits")
                    )
                )
            }
            appWidgetManager.updateAppWidget(widgetId, views)
        }
    }

    private fun bindRow(views: RemoteViews, viewId: Int, text: String) {
        if (text.isNotEmpty()) {
            views.setViewVisibility(viewId, View.VISIBLE)
            views.setTextViewText(viewId, "○ $text")
        } else {
            views.setViewVisibility(viewId, View.GONE)
        }
    }
}
