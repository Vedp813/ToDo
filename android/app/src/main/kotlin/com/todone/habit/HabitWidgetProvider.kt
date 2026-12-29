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
import android.graphics.Path
import android.graphics.RectF
import android.net.Uri
import android.os.Bundle
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetBackgroundIntent
import es.antonborri.home_widget.HomeWidgetProvider
import org.json.JSONArray
import org.json.JSONObject

class HabitWidgetProvider : HomeWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences
    ) {
        for (widgetId in appWidgetIds) {
            updateSingleWidget(context, appWidgetManager, widgetId, widgetData)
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
        updateSingleWidget(context, appWidgetManager, appWidgetId, widgetData)
    }

    override fun onDeleted(context: Context, appWidgetIds: IntArray) {
        super.onDeleted(context, appWidgetIds)
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE).edit()
        for (id in appWidgetIds) {
            prefs.remove(PREF_PREFIX_KEY + id)
        }
        prefs.apply()
    }

    companion object {
        const val PREFS_NAME = "com.todone.habit.HabitWidgetPrefs"
        const val PREF_PREFIX_KEY = "habit_id_for_widget_"

        fun saveHabitIdForWidget(context: Context, appWidgetId: Int, habitId: String) {
            context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                .edit()
                .putString(PREF_PREFIX_KEY + appWidgetId, habitId)
                .apply()
        }

        fun loadHabitIdForWidget(context: Context, appWidgetId: Int): String? {
            return context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                .getString(PREF_PREFIX_KEY + appWidgetId, null)
        }

        fun loadAllHabits(widgetData: SharedPreferences): List<JSONObject> {
            val raw = widgetData.getString("discipline_habits_json", null) ?: return emptyList()
            return try {
                val arr = JSONArray(raw)
                List(arr.length()) { arr.getJSONObject(it) }
            } catch (_: Exception) {
                emptyList()
            }
        }

        fun parseAccentColor(colorHex: String): Int {
            return try {
                Color.parseColor(colorHex)
            } catch (_: Exception) {
                Color.parseColor("#8B5CF6")
            }
        }

        fun blendTintedEmpty(accentColor: Int, ratio: Float = 0.15f): Int {
            val baseR = 0x1E
            val baseG = 0x22
            val baseB = 0x30
            val r = (baseR + (Color.red(accentColor) - baseR) * ratio).toInt().coerceIn(0, 255)
            val g = (baseG + (Color.green(accentColor) - baseG) * ratio).toInt().coerceIn(0, 255)
            val b = (baseB + (Color.blue(accentColor) - baseB) * ratio).toInt().coerceIn(0, 255)
            return Color.rgb(r, g, b)
        }

        fun renderCheckButtonBitmap(
            accentColor: Int,
            doneToday: Boolean,
            slippedQuit: Boolean,
            sizePx: Int = 96
        ): Bitmap {
            val bmp = Bitmap.createBitmap(sizePx, sizePx, Bitmap.Config.ARGB_8888)
            val canvas = Canvas(bmp)
            val radius = sizePx * 0.34f
            val danger = Color.parseColor("#EF4444")

            val bgPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                style = Paint.Style.FILL
                color = when {
                    doneToday -> accentColor
                    slippedQuit -> Color.argb(46, 239, 68, 68)
                    else -> Color.argb(38, Color.red(accentColor), Color.green(accentColor), Color.blue(accentColor))
                }
            }
            val rect = RectF(2f, 2f, sizePx - 2f, sizePx - 2f)
            canvas.drawRoundRect(rect, radius, radius, bgPaint)

            if (!doneToday) {
                val borderPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                    style = Paint.Style.STROKE
                    strokeWidth = sizePx * 0.045f
                    color = if (slippedQuit) {
                        Color.argb(150, 239, 68, 68)
                    } else {
                        Color.argb(120, Color.red(accentColor), Color.green(accentColor), Color.blue(accentColor))
                    }
                }
                canvas.drawRoundRect(rect, radius, radius, borderPaint)
            }

            val iconPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                style = Paint.Style.STROKE
                strokeCap = Paint.Cap.ROUND
                strokeJoin = Paint.Join.ROUND
                strokeWidth = sizePx * 0.10f
                color = when {
                    doneToday -> Color.WHITE
                    slippedQuit -> danger
                    else -> accentColor
                }
            }

            if (doneToday) {
                val path = Path().apply {
                    moveTo(sizePx * 0.29f, sizePx * 0.52f)
                    lineTo(sizePx * 0.45f, sizePx * 0.67f)
                    lineTo(sizePx * 0.72f, sizePx * 0.36f)
                }
                canvas.drawPath(path, iconPaint)
            } else if (slippedQuit) {
                canvas.drawLine(sizePx * 0.5f, sizePx * 0.28f, sizePx * 0.5f, sizePx * 0.56f, iconPaint)
                val dotPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                    style = Paint.Style.FILL
                    color = danger
                }
                canvas.drawCircle(sizePx * 0.5f, sizePx * 0.71f, sizePx * 0.055f, dotPaint)
            } else {
                val path = Path().apply {
                    moveTo(sizePx * 0.30f, sizePx * 0.52f)
                    lineTo(sizePx * 0.45f, sizePx * 0.66f)
                    lineTo(sizePx * 0.71f, sizePx * 0.37f)
                }
                iconPaint.alpha = 215
                canvas.drawPath(path, iconPaint)
            }

            return bmp
        }

        fun updateSingleWidget(
            context: Context,
            appWidgetManager: AppWidgetManager,
            appWidgetId: Int,
            widgetData: SharedPreferences
        ) {
            val views = RemoteViews(context.packageName, R.layout.habit_widget_layout)
            val habits = loadAllHabits(widgetData)
            val chosenId = loadHabitIdForWidget(context, appWidgetId)

            val habit = habits.firstOrNull { it.optString("id") == chosenId }
                ?: habits.firstOrNull()

            val launchIntent = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
            val openAppPending = PendingIntent.getActivity(
                context,
                appWidgetId,
                launchIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            views.setOnClickPendingIntent(R.id.widget_root, openAppPending)

            if (habit == null) {
                val violet = Color.parseColor("#8B5CF6")
                views.setTextViewText(R.id.widget_habit_name, "To-Done")
                views.setTextViewText(R.id.widget_habit_sub, "Tap to add a habit")
                views.setImageViewBitmap(
                    R.id.widget_checkin_btn,
                    renderCheckButtonBitmap(violet, doneToday = false, slippedQuit = false)
                )
                views.setOnClickPendingIntent(R.id.widget_checkin_btn, openAppPending)
                appWidgetManager.updateAppWidget(appWidgetId, views)
                return
            }

            val habitId = habit.optString("id")
            val name = habit.optString("name", "Habit")
            val colorHex = habit.optString("color", "#8B5CF6")
            val streak = habit.optInt("streak", 0)
            val doneToday = habit.optBoolean("done_today", false)
            val slippedQuit = habit.optBoolean("slipped_today", false)
            val isQuit = habit.optBoolean("is_quit", false)
            val todayLabel = habit.optString("today_label", "")
            val accentColor = parseAccentColor(colorHex)

            val subtitle = if (streak > 0) {
                val streakText = if (isQuit) "${streak}d clean" else "${streak}d streak"
                if (todayLabel.isNotEmpty()) "$streakText · $todayLabel" else streakText
            } else {
                todayLabel.ifEmpty { "Start today" }
            }

            views.setTextViewText(R.id.widget_habit_name, name)
            views.setTextViewText(R.id.widget_habit_sub, subtitle)
            views.setTextColor(
                R.id.widget_habit_sub,
                if (doneToday) accentColor else Color.parseColor("#94A3B8")
            )

            views.setImageViewBitmap(
                R.id.widget_checkin_btn,
                renderCheckButtonBitmap(accentColor, doneToday, slippedQuit)
            )

            val checkinPending = HomeWidgetBackgroundIntent.getBroadcast(
                context,
                Uri.parse("discipline://checkin?habitId=$habitId")
            )
            views.setOnClickPendingIntent(R.id.widget_checkin_btn, checkinPending)

            val options = appWidgetManager.getAppWidgetOptions(appWidgetId)
            val minWidthDp = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 160)
            val weeksToShow = when {
                minWidthDp >= 270 -> 16
                minWidthDp >= 200 -> 12
                else -> 8
            }

            val daysJson = habit.optJSONArray("days")
            val totalWeeks = habit.optInt("weeks", 16)
            val gridBitmap = renderGridBitmap(daysJson, totalWeeks, weeksToShow, accentColor)
            views.setImageViewBitmap(R.id.widget_grid_image, gridBitmap)

            appWidgetManager.updateAppWidget(appWidgetId, views)
        }

        private fun renderGridBitmap(
            daysJson: JSONArray?,
            totalWeeks: Int,
            weeksToShow: Int,
            accentColor: Int
        ): Bitmap {
            val cols = weeksToShow.coerceIn(7, totalWeeks)
            val rows = 7
            val tileSize = 26f
            val spacing = 7.5f
            val radius = 7.5f

            val width = (cols * tileSize + (cols - 1) * spacing).toInt().coerceAtLeast(1)
            val height = (rows * tileSize + (rows - 1) * spacing).toInt().coerceAtLeast(1)

            val bitmap = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
            val canvas = Canvas(bitmap)
            val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply { style = Paint.Style.FILL }

            val emptyColor = blendTintedEmpty(accentColor, 0.15f)
            val futureColor = Color.argb(72, 30, 34, 48)
            val dangerColor = Color.argb(96, 239, 68, 68)
            val shieldColor = Color.argb(150, 56, 189, 248) // Frosted Streak Shield tile (-0.5)
            val startCol = (totalWeeks - cols).coerceAtLeast(0)

            for (c in 0 until cols) {
                for (r in 0 until rows) {
                    val idx = (startCol + c) * 7 + r
                    val progress = if (daysJson != null && idx < daysJson.length()) {
                        daysJson.optDouble(idx, 0.0)
                    } else {
                        0.0
                    }

                    paint.color = when {
                        progress <= -1.5 -> futureColor
                        progress <= -0.9 -> dangerColor
                        progress < -0.3 -> shieldColor
                        progress >= 1.0 -> accentColor
                        progress > 0.0 -> {
                            val alpha = ((0.32 + progress * 0.56).coerceIn(0.32, 0.88) * 255).toInt()
                            Color.argb(alpha, Color.red(accentColor), Color.green(accentColor), Color.blue(accentColor))
                        }
                        else -> emptyColor
                    }

                    val x = c * (tileSize + spacing)
                    val y = r * (tileSize + spacing)
                    canvas.drawRoundRect(RectF(x, y, x + tileSize, y + tileSize), radius, radius, paint)
                }
            }

            return bitmap
        }
    }
}
