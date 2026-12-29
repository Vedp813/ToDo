package com.todone.habit

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.RectF
import android.net.Uri
import android.os.Bundle
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetBackgroundIntent
import es.antonborri.home_widget.HomeWidgetProvider
import org.json.JSONArray

/**
 * HabitKit-style Multi-Habit List & 7-Day Micro-Grid Home Screen Widget (4x2 / 4x3 resizable).
 * Displays up to 4 active habits with individual <100ms background 1-tap check-in buttons.
 */
class MultiHabitWidgetProvider : HomeWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences
    ) {
        for (widgetId in appWidgetIds) {
            updateMultiWidget(context, appWidgetManager, widgetId, widgetData)
        }
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: Bundle
    ) {
        super.onAppWidgetOptionsChanged(context, appWidgetManager, appWidgetId, newOptions)
        val widgetData = context.getSharedPreferences("HomeWidgetPreferences", Context.MODE_PRIVATE)
        updateMultiWidget(context, appWidgetManager, appWidgetId, widgetData)
    }

    companion object {
        private val ROW_IDS = intArrayOf(
            R.id.multi_row_0,
            R.id.multi_row_1,
            R.id.multi_row_2,
            R.id.multi_row_3
        )
        private val NAME_IDS = intArrayOf(
            R.id.multi_name_0,
            R.id.multi_name_1,
            R.id.multi_name_2,
            R.id.multi_name_3
        )
        private val STRIP_IDS = intArrayOf(
            R.id.multi_strip_0,
            R.id.multi_strip_1,
            R.id.multi_strip_2,
            R.id.multi_strip_3
        )
        private val BTN_IDS = intArrayOf(
            R.id.multi_btn_0,
            R.id.multi_btn_1,
            R.id.multi_btn_2,
            R.id.multi_btn_3
        )

        fun updateMultiWidget(
            context: Context,
            appWidgetManager: AppWidgetManager,
            appWidgetId: Int,
            widgetData: SharedPreferences
        ) {
            val views = RemoteViews(context.packageName, R.layout.multi_habit_widget_layout)
            val habits = HabitWidgetProvider.loadAllHabits(widgetData)

            val launchIntent = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
            val openAppPending = PendingIntent.getActivity(
                context,
                9000 + appWidgetId,
                launchIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            views.setOnClickPendingIntent(R.id.multi_widget_root, openAppPending)

            if (habits.isEmpty()) {
                views.setTextViewText(R.id.multi_widget_count, "0 / 0")
                views.setViewVisibility(R.id.multi_widget_empty, View.VISIBLE)
                for (rowId in ROW_IDS) {
                    views.setViewVisibility(rowId, View.GONE)
                }
                appWidgetManager.updateAppWidget(appWidgetId, views)
                return
            }

            views.setViewVisibility(R.id.multi_widget_empty, View.GONE)
            val doneCount = habits.count { it.optBoolean("done_today", false) }
            views.setTextViewText(R.id.multi_widget_count, "$doneCount / ${habits.size} done")
            views.setTextColor(
                R.id.multi_widget_count,
                if (doneCount == habits.size) Color.parseColor("#10B981") else Color.parseColor("#8B5CF6")
            )

            val options = appWidgetManager.getAppWidgetOptions(appWidgetId)
            val minHeightDp = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, 130)
            val maxRows = if (minHeightDp >= 170) 4 else 3
            val shown = habits.take(maxRows)

            for (i in ROW_IDS.indices) {
                if (i >= shown.size) {
                    views.setViewVisibility(ROW_IDS[i], View.GONE)
                    continue
                }
                views.setViewVisibility(ROW_IDS[i], View.VISIBLE)
                val h = shown[i]
                val habitId = h.optString("id")
                val name = h.optString("name", "Habit")
                val accent = HabitWidgetProvider.parseAccentColor(h.optString("color", "#8B5CF6"))
                val doneToday = h.optBoolean("done_today", false)
                val slippedQuit = h.optBoolean("slipped_today", false)

                views.setTextViewText(NAME_IDS[i], name)
                views.setImageViewBitmap(
                    STRIP_IDS[i],
                    renderSevenDayStripBitmap(h.optJSONArray("days"), accent)
                )
                views.setImageViewBitmap(
                    BTN_IDS[i],
                    HabitWidgetProvider.renderCheckButtonBitmap(
                        accent,
                        doneToday = doneToday,
                        slippedQuit = slippedQuit,
                        sizePx = 76
                    )
                )

                val checkinPending = HomeWidgetBackgroundIntent.getBroadcast(
                    context,
                    Uri.parse("discipline://checkin?habitId=$habitId")
                )
                views.setOnClickPendingIntent(BTN_IDS[i], checkinPending)
            }

            appWidgetManager.updateAppWidget(appWidgetId, views)
        }

        private fun renderSevenDayStripBitmap(daysJson: JSONArray?, accentColor: Int): Bitmap {
            val recent = ArrayList<Double>(7)
            if (daysJson != null) {
                for (idx in daysJson.length() - 1 downTo 0) {
                    val v = daysJson.optDouble(idx, 0.0)
                    if (v > -1.5) {
                        recent.add(0, v)
                        if (recent.size == 7) break
                    }
                }
            }
            while (recent.size < 7) {
                recent.add(0, 0.0)
            }

            val tile = 28f
            val gap = 8f
            val radius = 8f
            val w = (7 * tile + 6 * gap).toInt()
            val h = tile.toInt()

            val bmp = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
            val canvas = Canvas(bmp)
            val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply { style = Paint.Style.FILL }
            val emptyColor = HabitWidgetProvider.blendTintedEmpty(accentColor, 0.16f)
            val dangerColor = Color.argb(100, 239, 68, 68)
            val shieldColor = Color.argb(150, 56, 189, 248)

            for (i in 0 until 7) {
                val p = recent[i]
                paint.color = when {
                    p <= -0.9 -> dangerColor
                    p < -0.3 -> shieldColor
                    p >= 1.0 -> accentColor
                    p > 0.0 -> {
                        val alpha = ((0.35 + p * 0.55).coerceIn(0.35, 0.90) * 255).toInt()
                        Color.argb(alpha, Color.red(accentColor), Color.green(accentColor), Color.blue(accentColor))
                    }
                    else -> emptyColor
                }
                val x = i * (tile + gap)
                canvas.drawRoundRect(RectF(x, 0f, x + tile, tile), radius, radius, paint)
            }

            return bmp
        }
    }
}
