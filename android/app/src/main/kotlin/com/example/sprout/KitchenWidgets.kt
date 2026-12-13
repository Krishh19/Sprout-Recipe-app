package com.example.sprout

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews

open class KitchenWidget : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        val groceries = this is GroceryWidget
        val view = RemoteViews(context.packageName, if (groceries) R.layout.grocery_widget else R.layout.kitchen_widget)
        fun link(id: Int, destination: String) {
            val launch = Intent(context, MainActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP)
                .putExtra("sprout.shortcut", destination)
            view.setOnClickPendingIntent(id, PendingIntent.getActivity(context, id, launch,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE))
        }
        if (groceries) {
            val count = context.getSharedPreferences("widgets", Context.MODE_PRIVATE).getInt("remaining", -1)
            view.setTextViewText(R.id.remaining, when (count) {
                -1 -> "Open list"
                0 -> "All caught up"
                1 -> "1 item left"
                else -> "$count items left"
            })
            link(R.id.groceries, "groceries")
        } else {
            link(R.id.scan, "scan")
            link(R.id.explore, "explore")
        }
        if (ids.isNotEmpty()) manager.updateAppWidget(ids, view)
    }
}

class GroceryWidget : KitchenWidget() {
    fun refresh(context: Context) {
        val manager = AppWidgetManager.getInstance(context)
        onUpdate(context, manager, manager.getAppWidgetIds(ComponentName(context, javaClass)))
    }
}
