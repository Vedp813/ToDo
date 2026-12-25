package com.app.todo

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
 * Shown automatically when the user adds a Discipline Habit widget to their Android home screen,
 * letting them choose which specific habit this widget instance tracks.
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

        if (appWidgetId == AppWidgetManager.INVALID_APPWIDGET_ID) {
            finish()
            return
        }

        val widgetData = getSharedPreferences("HomeWidgetPreferences", Context.MODE_PRIVATE)
        val habits = HabitWidgetProvider.loadAllHabits(widgetData)

        val listView = findViewById<ListView>(R.id.config_habit_list)
        val emptyText = findViewById<TextView>(R.id.config_empty_text)

        if (habits.isEmpty()) {
            emptyText.visibility = View.VISIBLE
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
                view.setTextColor(Color.parseColor("#FAF6F0"))
                view.textSize = 16f
                view.setPadding(16, 28, 16, 28)
                return view
            }
        }

        listView.adapter = adapter
        listView.setOnItemClickListener { _, _, position, _ ->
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
