package ch.zemax.miam_planning

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.net.Uri
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import org.json.JSONObject

private const val OPEN_APP = "Ouvrez Popote pour mettre à jour"

private fun RemoteViews.opens(context: Context, screen: String) {
    setOnClickPendingIntent(
        R.id.widget_root,
        HomeWidgetLaunchIntent.getActivity(
            context,
            MainActivity::class.java,
            Uri.parse("popote://open/$screen"),
        ),
    )
}

/** Agenda, poubelles, tâches et repas d'aujourd'hui et de demain. */
class TodayWidget : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        val key = SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date())
        val day = try {
            JSONObject(widgetData.getString("today", null) ?: "{}").optJSONObject(key)
        } catch (e: org.json.JSONException) {
            null
        }
        val views = RemoteViews(context.packageName, R.layout.today_widget)
        if (day == null) {
            views.setTextViewText(R.id.widget_title, "Popote")
            views.setTextViewText(R.id.widget_body, OPEN_APP)
            views.setViewVisibility(R.id.widget_tomorrow_title, View.GONE)
            views.setViewVisibility(R.id.widget_tomorrow, View.GONE)
        } else {
            views.setTextViewText(R.id.widget_title, day.optString("title"))
            views.setTextViewText(
                R.id.widget_body,
                day.optString("today").ifEmpty { "Rien de prévu" },
            )
            val tomorrow = day.optString("tomorrow")
            val visible = if (tomorrow.isEmpty()) View.GONE else View.VISIBLE
            views.setViewVisibility(R.id.widget_tomorrow_title, visible)
            views.setViewVisibility(R.id.widget_tomorrow, visible)
            views.setTextViewText(R.id.widget_tomorrow, tomorrow)
        }
        views.opens(context, "agenda")
        appWidgetIds.forEach { appWidgetManager.updateAppWidget(it, views) }
    }
}

/** Articles restants de la liste de courses. */
class ShoppingWidget : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        val views = RemoteViews(context.packageName, R.layout.shopping_widget)
        views.setTextViewText(
            R.id.widget_title,
            widgetData.getString("shopping_title", null) ?: "Courses",
        )
        views.setTextViewText(
            R.id.widget_body,
            widgetData.getString("shopping_items", null) ?: OPEN_APP,
        )
        views.opens(context, "shopping")
        appWidgetIds.forEach { appWidgetManager.updateAppWidget(it, views) }
    }
}
