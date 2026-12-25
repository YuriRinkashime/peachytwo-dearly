package com.yuri.dearly.widgets

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.net.Uri
import android.widget.RemoteViews
import com.yuri.dearly.MainActivity
import com.yuri.dearly.R
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider

class DearlyPetWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        val petName = widgetData.getString("dearly_pet_name", null)
            ?.takeIf { it.isNotBlank() } ?: "Adopt your pet"
        val speciesStage = widgetData.getString("dearly_pet_species_stage", null)
            ?.takeIf { it.isNotBlank() } ?: "🥚 Cozy Companion"
        val summary = widgetData.getString("dearly_pet_summary", null)
            ?.takeIf { it.isNotBlank() } ?: "Hatch a shared pet together 💕"
        val streak = widgetData.getString("dearly_pet_streak", null)
            ?.takeIf { it.isNotBlank() } ?: "Tap to visit Pet Room"

        val pendingIntent = HomeWidgetLaunchIntent.getActivity(
            context,
            MainActivity::class.java,
            Uri.parse("dearly://widget/pet"),
        )

        appWidgetIds.forEach { widgetId ->
            val views = RemoteViews(context.packageName, R.layout.widget_dearly_pet).apply {
                setOnClickPendingIntent(R.id.widget_root, pendingIntent)
                setTextViewText(R.id.widget_pet_name, petName)
                setTextViewText(R.id.widget_pet_species_stage, speciesStage)
                setTextViewText(R.id.widget_pet_summary, summary)
                setTextViewText(R.id.widget_pet_streak, streak)
            }
            appWidgetManager.updateAppWidget(widgetId, views)
        }
    }
}
