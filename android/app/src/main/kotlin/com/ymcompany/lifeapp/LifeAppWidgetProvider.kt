package com.ymcompany.lifeapp

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.view.View
import android.widget.RemoteViews
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Locale
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider

/**
 * Home screen widget: today's routines (done / total), the next routine to
 * do and the day streak. The app writes the text, already in its language,
 * through home_widget; tapping the widget opens the app on Today. Once the
 * day it was written for is over, it shows the "new day" line instead of
 * yesterday's numbers until the app is opened again.
 */
class LifeAppWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray, widgetData: SharedPreferences) {
        appWidgetIds.forEach { widgetId ->
            val views = RemoteViews(context.packageName, R.layout.life_app_widget).apply {
                val stale = widgetData.getString("today_day", null) != currentDay(widgetData)
                val routines = if (stale) widgetData.getString("new_day_title", null) else widgetData.getString("today_routines", null)
                val next = if (stale) widgetData.getString("new_day_body", null) else widgetData.getString("today_next", null)
                val streak = if (stale) null else widgetData.getString("today_streak", null)

                setTextViewText(R.id.widget_routines, routines ?: context.getString(R.string.app_name))
                setTextViewText(R.id.widget_next, next ?: "")
                setViewVisibility(R.id.widget_next, if (next.isNullOrEmpty()) View.GONE else View.VISIBLE)
                setTextViewText(R.id.widget_streak, streak ?: "")
                setViewVisibility(R.id.widget_streak, if (streak.isNullOrEmpty()) View.GONE else View.VISIBLE)

                val open = HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java)
                setOnClickPendingIntent(R.id.widget_root, open)
            }
            appWidgetManager.updateAppWidget(widgetId, views)
        }
    }

    /** The app's "today" (yyyy-MM-dd), which starts at the user's day start hour. */
    private fun currentDay(widgetData: SharedPreferences): String {
        val dayStart = widgetData.getString("day_start_hour", null)?.toIntOrNull() ?: 4
        val calendar = Calendar.getInstance()
        calendar.add(Calendar.HOUR_OF_DAY, -dayStart)
        return SimpleDateFormat("yyyy-MM-dd", Locale.US).format(calendar.time)
    }
}
