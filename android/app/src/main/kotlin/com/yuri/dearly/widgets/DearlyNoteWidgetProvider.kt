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

class DearlyNoteWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        val content = widgetData.getString("dearly_note_content", null)
            ?.takeIf { it.isNotBlank() }
            ?: "Leave a sweet sticky love note for each other 💕"
        val author = widgetData.getString("dearly_note_author", null)
            ?.takeIf { it.isNotBlank() } ?: "Peachytwo Dearly"
        val tint = widgetData.getString("dearly_note_tint", "blush") ?: "blush"
        val hearted = widgetData.getBoolean("dearly_note_hearted", false)

        val bgRes = when (tint) {
            "peach" -> R.drawable.widget_card_note_peach
            "butter" -> R.drawable.widget_card_note_butter
            "mint" -> R.drawable.widget_card_note_mint
            "lavender" -> R.drawable.widget_card_note_lavender
            else -> R.drawable.widget_card_note_blush
        }

        val pendingIntent = HomeWidgetLaunchIntent.getActivity(
            context,
            MainActivity::class.java,
            Uri.parse("dearly://widget/home"),
        )

        appWidgetIds.forEach { widgetId ->
            val views = RemoteViews(context.packageName, R.layout.widget_dearly_note).apply {
                setInt(R.id.widget_root, "setBackgroundResource", bgRes)
                setOnClickPendingIntent(R.id.widget_root, pendingIntent)
                setTextViewText(R.id.widget_note_content, content)
                setTextViewText(R.id.widget_note_author, author)
                setViewVisibility(
                    R.id.widget_note_heart,
                    if (hearted) View.VISIBLE else View.GONE,
                )
            }
            appWidgetManager.updateAppWidget(widgetId, views)
        }
    }
}
