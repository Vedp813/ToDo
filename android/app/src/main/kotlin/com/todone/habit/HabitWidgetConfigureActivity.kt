package com.todone.habit

import android.app.Activity
import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.os.Bundle
import android.view.View
import android.view.ViewGroup
import android.widget.ArrayAdapter
import android.widget.ListView
import android.widget.TextView

/**
 * Shown when the user places a To-Done Habit Grid widget on their Android Home Screen,
 * letting them choose which habit to pin — plus a friendly preview mode if opened directly.
 */
class HabitWidgetConfigureActivity : Activity() {

    private var appWidgetId = AppWidgetManager.INVALID_APPWIDGET_ID

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setResult(RESULT_CANCELED)
        setContentView(R.layout.habit_widget_configure)

        appWidgetId = intent?.extras?.getInt(
            AppWidgetManager.EXTRA_APPWIDGET_ID,
            AppWidgetManager.INVALID_APPWIDGET_ID
        ) ?: AppWidgetManager.INVALID_APPWIDGET_ID

        val isPreviewMode = appWidgetId == AppWidgetManager.INVALID_APPWIDGET_ID

        val widgetData = getSharedPreferences("HomeWidgetPreferences", Context.MODE_PRIVATE)
        val habits = HabitWidgetProvider.loadAllHabits(widgetData)

        val listView = findViewById<ListView>(R.id.config_habit_list)
        val emptyText = findViewById<TextView>(R.id.config_empty_text)

        if (habits.isEmpty()) {
            emptyText.visibility = View.VISIBLE
            emptyText.text = if (isPreviewMode) {
                "Open To-Done to create your first habit, then pin a Home Screen Widget!"
            } else {
                "Create a habit in To-Done first, then add this widget."
            }
            emptyText.setOnClickListener {
                startActivity(Intent(this, MainActivity::class.java))
                finish()
            }
            listView.visibility = View.GONE
            return
        }

        val labels = habits.map { h ->
            val name = h.optString("name", "Habit")
            val streak = h.optInt("streak", 0)
            if (streak > 0) "$name  ·  ${streak}d streak" else name
        }

        val adapter = object : ArrayAdapter<String>(
            this,
            android.R.layout.simple_list_item_1,
            labels
        ) {
            override fun getView(position: Int, convertView: View?, parent: ViewGroup): View {
                val view = super.getView(position, convertView, parent) as TextView
                view.setTextColor(Color.parseColor("#F8FAFC"))
                view.textSize = 16f
                view.setPadding(24, 32, 24, 32)
                return view
            }
        }

        listView.adapter = adapter
        listView.setOnItemClickListener { _, _, position, _ ->
            if (isPreviewMode) {
                startActivity(Intent(this, MainActivity::class.java))
                finish()
                return@setOnItemClickListener
            }

            val chosen = habits[position]
            val habitId = chosen.optString("id")
            HabitWidgetProvider.saveHabitIdForWidget(this, appWidgetId, habitId)

            val appWidgetManager = AppWidgetManager.getInstance(this)
            HabitWidgetProvider.updateSingleWidget(this, appWidgetManager, appWidgetId, widgetData)

            val resultValue = Intent().putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, appWidgetId)
            setResult(RESULT_OK, resultValue)
            finish()
        }
    }
}
