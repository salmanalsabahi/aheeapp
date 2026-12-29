package com.example.aheeapp

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Build
import android.widget.RemoteViews

class MunazzamHomeWidgetProvider : AppWidgetProvider() {
    companion object {
        private const val PREFS_NAME = "munazzam_home_widget_prefs"
        private const val KEY_SALES = "today_sales"
        private const val KEY_TASK = "next_task"
        private const val KEY_DOC = "nearest_doc"
        private const val KEY_UPDATED = "updated_at"

        fun saveAndRefresh(
            context: Context,
            todaySales: String,
            nextTask: String,
            nearestDoc: String,
            updatedAt: String
        ) {
            context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                .edit()
                .putString(KEY_SALES, todaySales)
                .putString(KEY_TASK, nextTask)
                .putString(KEY_DOC, nearestDoc)
                .putString(KEY_UPDATED, updatedAt)
                .apply()

            val manager = AppWidgetManager.getInstance(context)
            val component = ComponentName(context, MunazzamHomeWidgetProvider::class.java)
            val ids = manager.getAppWidgetIds(component)
            if (ids.isNotEmpty()) {
                for (id in ids) {
                    updateAppWidget(context, manager, id)
                }
            }
        }

        private fun updateAppWidget(
            context: Context,
            appWidgetManager: AppWidgetManager,
            appWidgetId: Int
        ) {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val sales = prefs.getString(KEY_SALES, "0") ?: "0"
            val task = prefs.getString(KEY_TASK, "لا توجد مهام معلقة") ?: "لا توجد مهام معلقة"
            val doc = prefs.getString(KEY_DOC, "جميع الوثائق آمنة") ?: "جميع الوثائق آمنة"
            val updated = prefs.getString(KEY_UPDATED, "--:--") ?: "--:--"

            val views = RemoteViews(context.packageName, R.layout.munazzam_home_widget)
            views.setTextViewText(R.id.widget_today_sales, sales)
            views.setTextViewText(R.id.widget_next_task, task)
            views.setTextViewText(R.id.widget_nearest_doc, doc)
            views.setTextViewText(R.id.widget_updated_at, updated)

            val launchIntent = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
            val flags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            } else {
                PendingIntent.FLAG_UPDATE_CURRENT
            }
            val pendingIntent = PendingIntent.getActivity(context, 0, launchIntent, flags)
            views.setOnClickPendingIntent(R.id.widget_root, pendingIntent)

            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        for (appWidgetId in appWidgetIds) {
            updateAppWidget(context, appWidgetManager, appWidgetId)
        }
    }
}
