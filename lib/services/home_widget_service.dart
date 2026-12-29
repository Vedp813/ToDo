import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:home_widget/home_widget.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/habit.dart';
import 'notification_service.dart';

/// Shared App Group identifier used by the iOS WidgetKit extension.
const String kAppGroupId = 'group.com.app.todo.discipline';

/// Keys stored in HomeWidget shared native storage (Android SharedPreferences / iOS UserDefaults).
const String kWidgetHabitsKey = 'discipline_habits_json';
const String kWidgetUpdatedAtKey = 'discipline_updated_at';
const String kWidgetPendingCheckinsKey = 'discipline_pending_checkins';

const String kAndroidWidgetProvider = 'HabitWidgetProvider';
const String kAndroidMultiWidgetProvider = 'MultiHabitWidgetProvider';
const String kIOSWidgetKind = 'DisciplineHabitWidget';
const String kIOSMultiWidgetKind = 'MultiHabitListWidget';

/// Top-level <100ms background callback invoked when a user taps check-in
/// directly on an Android Home Screen Widget or Notification Action button.
@pragma('vm:entry-point')
Future<void> homeWidgetBackgroundCallback(Uri? uri) async {
  if (uri == null || uri.host != 'checkin') return;
  final habitId = uri.queryParameters['habitId'];
  if (habitId == null || habitId.isEmpty) return;

  try {
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    final raw = prefs.getString('habitgrid.habits.v1');
    if (raw == null) return;

    final decoded = (jsonDecode(raw) as List)
        .whereType<Map<String, dynamic>>()
        .map(Habit.fromJson)
        .toList();

    final idx =
        decoded.indexWhere((h) => h.id == habitId && h.deletedAt == null);
    if (idx == -1) return;

    final habit = decoded[idx];
    final today = dateOnly(DateTime.now());
    final todayKey = formatDateKey(today);
    final nowUtc = DateTime.now().toUtc();
    final newEntries = Map<String, HabitEntry>.from(habit.entries);
    final existing = habit.entryForDate(today);

    if (habit.isQuit) {
      // Toggle explicit Verified Clean Day (never accidentally logs a slip from a 1-tap widget!)
      if (habit.isVerifiedCleanOn(today, now: today) && existing != null) {
        newEntries[todayKey] = existing.copyWith(
          value: 0.0,
          deletedAt: nowUtc,
          updatedAt: nowUtc,
        );
      } else {
        newEntries[todayKey] = HabitEntry(
          id: existing?.id ?? '${habitId}_$todayKey',
          habitId: habitId,
          date: todayKey,
          value: 0.0,
          entryKind: EntryKind.progress,
          note: existing?.note,
          updatedAt: nowUtc,
        );
      }
    } else {
      final curVal = habit.valueForDate(today);
      double nextVal;
      if (habit.trackingType == TrackingType.boolean) {
        nextVal = curVal >= habit.targetValue ? 0.0 : habit.targetValue;
      } else if (habit.trackingType == TrackingType.count) {
        nextVal = curVal >= habit.targetValue ? 0.0 : curVal + 1.0;
      } else {
        nextVal = curVal >= habit.targetValue ? 0.0 : habit.targetValue;
      }

      newEntries[todayKey] = HabitEntry(
        id: existing?.id ?? '${habitId}_$todayKey',
        habitId: habitId,
        date: todayKey,
        value: nextVal,
        entryKind: EntryKind.progress,
        note: existing?.note,
        updatedAt: nowUtc,
      );
    }

    decoded[idx] = habit.copyWith(entries: newEntries, updatedAt: nowUtc);
    await prefs.setString(
      'habitgrid.habits.v1',
      jsonEncode(decoded.map((h) => h.toJson()).toList()),
    );
    await prefs.setString('todone.dirty_since.v2', nowUtc.toIso8601String());

    final weekStart = prefs.getInt('habitgrid.week_start.v1') ?? 1;
    final digestEnabled =
        prefs.getBool('todone.smart_digest_enabled.v1') ?? true;
    final digestTime =
        prefs.getString('todone.smart_digest_time.v1') ?? '20:00';
    await HomeWidgetService.instance
        .syncWidgets(decoded, weekStartDay: weekStart);
    await NotificationService.instance.syncHabitReminders(
      decoded,
      smartDigestEnabled: digestEnabled,
      smartDigestTime: digestTime,
    );
  } catch (e) {
    debugPrint('HomeWidget background check-in error: $e');
  }
}

/// Bridges To-Done's Flutter habit store with native Android & iOS Home Screen Widgets.
class HomeWidgetService {
  HomeWidgetService._();
  static final HomeWidgetService instance = HomeWidgetService._();

  bool _initialized = false;
  bool _supported = true;

  Future<void> init() async {
    if (_initialized || kIsWeb) {
      if (kIsWeb) _supported = false;
      return;
    }
    try {
      await HomeWidget.setAppGroupId(kAppGroupId);
      await HomeWidget.registerInteractivityCallback(
        homeWidgetBackgroundCallback,
      );
      _initialized = true;
    } catch (e) {
      _supported = false;
      debugPrint('HomeWidgetService init skipped: $e');
    }
  }

  Future<void> syncWidgets(
    List<Habit> habits, {
    int weekStartDay = 1,
  }) async {
    await init();
    if (!_supported || !_initialized) return;

    try {
      final today = dateOnly(DateTime.now());
      final active = habits
          .where((h) => !h.isArchived && h.deletedAt == null)
          .toList()
        ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));

      final offset = weekStartDay == 7 ? today.weekday % 7 : today.weekday - 1;
      final currentWeekStart = today.subtract(Duration(days: offset));
      const totalWeeks = 16;
      final gridStart =
          currentWeekStart.subtract(const Duration(days: (totalWeeks - 1) * 7));

      final payload = active.map((h) {
        final days = <double>[];
        for (var i = 0; i < totalWeeks * 7; i++) {
          final d = gridStart.add(Duration(days: i));
          if (d.isAfter(today)) {
            days.add(-2.0);
          } else {
            days.add(
              double.parse(h.progressForDate(d, now: today).toStringAsFixed(2)),
            );
          }
        }

        final todayVal = h.valueForDate(today);
        String todayLabel;
        if (h.isQuit) {
          if (h.isSlippedOn(today, now: today)) {
            todayLabel = 'Slip logged';
          } else if (h.isVerifiedCleanOn(today, now: today)) {
            todayLabel = 'Verified clean';
          } else {
            todayLabel = h.formattedCleanTimer();
          }
        } else if (h.trackingType == TrackingType.boolean) {
          todayLabel = h.isCompletedOn(today, now: today)
              ? 'Done today'
              : 'Tap to complete';
        } else {
          final unit = h.unit.isEmpty ? '' : ' ${h.unit}';
          todayLabel =
              '${h.formattedValue(todayVal)} / ${h.formattedValue(h.targetValue)}$unit';
        }

        return {
          'id': h.id,
          'name': h.name,
          'description': h.description,
          'color': h.colorHex,
          'icon': h.icon,
          'streak': h.currentStreak(now: today),
          'is_quit': h.isQuit,
          'done_today': h.isCompletedOn(today, now: today),
          'slipped_today': h.isSlippedOn(today, now: today),
          'today_label': todayLabel,
          'weeks': totalWeeks,
          'days': days,
        };
      }).toList();

      await HomeWidget.saveWidgetData<String>(
        kWidgetHabitsKey,
        jsonEncode(payload),
      );
      await HomeWidget.saveWidgetData<String>(
        kWidgetUpdatedAtKey,
        DateTime.now().toUtc().toIso8601String(),
      );
      await HomeWidget.updateWidget(
        androidName: kAndroidWidgetProvider,
        iOSName: kIOSWidgetKind,
      );
      await HomeWidget.updateWidget(
        androidName: kAndroidMultiWidgetProvider,
        iOSName: kIOSMultiWidgetKind,
      );
    } catch (e) {
      debugPrint('HomeWidgetService sync skipped: $e');
    }
  }

  Future<List<Map<String, String>>> drainPendingIOSCheckins() async {
    await init();
    if (!_supported || !_initialized) return const [];
    try {
      final raw =
          await HomeWidget.getWidgetData<String>(kWidgetPendingCheckinsKey);
      if (raw == null || raw.isEmpty) return const [];
      await HomeWidget.saveWidgetData<String>(kWidgetPendingCheckinsKey, '');
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return decoded
          .whereType<Map>()
          .map((m) => {
                'habitId': (m['habitId'] ?? '').toString(),
                'date': (m['date'] ?? '').toString(),
              })
          .where((m) => m['habitId']!.isNotEmpty)
          .toList();
    } catch (e) {
      debugPrint('Drain iOS widget checkins error: $e');
      return const [];
    }
  }

  Future<bool> requestPinAndroidWidget({bool multiHabit = false}) async {
    await init();
    if (kIsWeb || !_supported || !_initialized) return false;
    try {
      final supported = await HomeWidget.isRequestPinWidgetSupported() ?? false;
      if (!supported) return false;
      await HomeWidget.requestPinWidget(
        androidName:
            multiHabit ? kAndroidMultiWidgetProvider : kAndroidWidgetProvider,
      );
      return true;
    } catch (e) {
      debugPrint('requestPinWidget error: $e');
      return false;
    }
  }
}
