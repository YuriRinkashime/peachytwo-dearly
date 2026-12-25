package com.yuri.dearly.widgets

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.net.Uri
import android.view.View
import android.widget.RemoteViews
import com.yuri.dearly.MainActivity
import com.yuri.dearly.R
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider

class DearlyMoodWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        val partnerName = widgetData.getString("dearly_mood_partner_name", null)
            ?.takeIf { it.isNotBlank() } ?: "Your Partner"
        val moodEmoji = widgetData.getString("dearly_mood_emoji", null)
            ?.takeIf { it.isNotBlank() } ?: "💕"
        val moodLabel = widgetData.getString("dearly_mood_label", null)
            ?.takeIf { it.isNotBlank() } ?: "Thinking of you"
        val timerBadge = widgetData.getString("dearly_mood_countdown_badge", null)
            ?.trim().orEmpty()
        val moodNote = widgetData.getString("dearly_mood_note", null)
            ?.takeIf { it.isNotBlank() } ?: "Tap to check in together 💕"
        val nextEvent = widgetData.getString("dearly_mood_next_event", null)
            ?.takeIf { it.isNotBlank() } ?: "✨ Add a countdown in Dearly"

        val pendingIntent = HomeWidgetLaunchIntent.getActivity(
            context,
            MainActivity::class.java,
            Uri.parse("dearly://widget/home"),
        )

        appWidgetIds.forEach { widgetId ->
            val views = RemoteViews(context.packageName, R.layout.widget_dearly_mood).apply {
                setOnClickPendingIntent(R.id.widget_root, pendingIntent)
                setTextViewText(R.id.widget_mood_partner, partnerName)
                setTextViewText(R.id.widget_mood_emoji, moodEmoji)
                setTextViewText(R.id.widget_mood_label, moodLabel)
                setTextViewText(R.id.widget_mood_note, moodNote)
                setTextViewText(R.id.widget_mood_next_event, nextEvent)
                if (timerBadge.isNotEmpty()) {
                    setTextViewText(R.id.widget_mood_timer, timerBadge)
                    setViewVisibility(R.id.widget_mood_timer, View.VISIBLE)
                } else {
                    setViewVisibility(R.id.widget_mood_timer, View.GONE)
                }
            }
            appWidgetManager.updateAppWidget(widgetId, views)
        }
    }
}
