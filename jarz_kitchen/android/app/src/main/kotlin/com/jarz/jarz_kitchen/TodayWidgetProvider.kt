package com.jarz.jarz_kitchen

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.net.Uri
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider

class TodayWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        val openApp = HomeWidgetLaunchIntent.getActivity(
            context, MainActivity::class.java, Uri.parse("jarzkitchen://widget/open")
        )
        val route = widgetData.getString("dinner_route", "") ?: ""
        val dinnerIntent = if (route.startsWith("/cook/")) {
            HomeWidgetLaunchIntent.getActivity(
                context, MainActivity::class.java, Uri.parse("jarzkitchen://widget$route")
            )
        } else {
            openApp
        }
        appWidgetIds.forEach { id ->
            val views = RemoteViews(context.packageName, R.layout.today_widget).apply {
                setTextViewText(
                    R.id.widget_dinner,
                    widgetData.getString("dinner", "Open Jarz Kitchen")
                )
                setTextViewText(R.id.widget_bag, widgetData.getString("bag", ""))
                setTextViewText(R.id.widget_training, widgetData.getString("training", ""))
                setTextViewText(R.id.widget_weighin, widgetData.getString("weighin", ""))
                setOnClickPendingIntent(R.id.widget_root, openApp)
                setOnClickPendingIntent(R.id.widget_dinner, dinnerIntent)
            }
            appWidgetManager.updateAppWidget(id, views)
        }
    }
}
