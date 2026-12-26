package com.myarc.my_arc

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.net.Uri
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider

class MyArcNotesWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences
    ) {
        appWidgetIds.forEach { widgetId ->
            val views = RemoteViews(context.packageName, R.layout.my_arc_widget_notes).apply {
                val title = widgetData.getString("pinned_note_title", "Thought Catcher") ?: "Thought Catcher"
                val snippet = widgetData.getString(
                    "pinned_note_snippet",
                    "Tap + Note to capture a thought, quote, checklist, or web clip."
                ) ?: ""
                val count = widgetData.getInt("notes_count", 0)

                setTextViewText(R.id.widget_notes_header, "PINNED NOTE • $count SAVED")
                setTextViewText(R.id.widget_note_title, title)
                setTextViewText(R.id.widget_note_snippet, snippet)

                val openNote = HomeWidgetLaunchIntent.getActivity(
                    context,
                    MainActivity::class.java,
                    Uri.parse("myarc://action/quick_note")
                )
                setOnClickPendingIntent(R.id.widget_notes_root, openNote)
                setOnClickPendingIntent(R.id.widget_notes_add, openNote)
            }
            appWidgetManager.updateAppWidget(widgetId, views)
        }
    }
}
