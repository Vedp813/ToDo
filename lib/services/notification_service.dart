import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../models/habit.dart';
import 'home_widget_service.dart';

enum NotificationTone { momentum, rescue, partial, steady }

class SmartNotificationCopy {
  final String title;
  final String body;
  final NotificationTone tone;

  const SmartNotificationCopy({
    required this.title,
    required this.body,
    required this.tone,
  });
}

class TestNotificationResult {
  final bool granted;
  final bool exactAlarmsPermitted;
  final SmartNotificationCopy preview;

  const TestNotificationResult({
    required this.granted,
    this.exactAlarmsPermitted = true,
    required this.preview,
  });
}

/// Top-level background callback for Android/iOS Notification Action buttons
/// ("✓ Mark Done" and "Snooze 30m") when tapped while the app is closed.
@pragma('vm:entry-point')
Future<void> notificationTapBackground(NotificationResponse response) async {
  await NotificationService.handleNotificationResponse(response, isBackground: true);
}

/// Manages 100% on-device adaptive iOS & Android habit reminder notifications
/// with Exact Alarm scheduling (`window=0` via `exactAllowWhileIdle`), monochrome
/// status-bar vector icon (`@drawable/ic_stat_todone`), interactive `"✓ Mark Done"`
/// & `"Snooze 30m"` action buttons, and instant completion auto-cancellation.
class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  bool _initialized = false;
  bool _supported = true;

  /// Optional foreground listener wired by HabitStore so tapping "✓ Mark Done"
  /// updates live UI state immediately when the app is in memory.
  Future<void> Function(String habitId)? onForegroundMarkDone;

  static const _channelId = 'todone_daily_reminders';
  static const _channelName = 'To-Done Smart Reminders';
  static const _channelDesc =
      'Exact behavior-aware local nudges tailored to your streaks and neglected habits.';

  static const String actionMarkDone = 'mark_done';
  static const String actionSnooze30m = 'snooze_30m';

  static const int _maxSlotsPerHabit = 4;
  static const int _maxTotalHabitSlots = 52;
  static const int _digestBaseId = 900000;
  static const int _digestSlots = 5;
  static const int _snoozeBaseId = 950000;
  static const int _testNotifId = 999999;

  Future<void> init() async {
    if (_initialized || kIsWeb) {
      if (kIsWeb) _supported = false;
      return;
    }

    try {
      tz_data.initializeTimeZones();
      _configureLocalTimezone();

      // Pure 1-bit white-on-transparent vector silhouette (@drawable/ic_stat_todone)
      const androidInit = AndroidInitializationSettings('ic_stat_todone');
      final darwinInit = DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
        notificationCategories: [
          DarwinNotificationCategory(
            'todone_habit_actions',
            actions: [
              DarwinNotificationAction.plain(
                actionMarkDone,
                '✓ Mark Done',
              ),
              DarwinNotificationAction.plain(
                actionSnooze30m,
                'Snooze 30m',
              ),
            ],
          ),
        ],
      );

      final settings = InitializationSettings(
        android: androidInit,
        iOS: darwinInit,
        macOS: darwinInit,
      );

      await _plugin.initialize(
        settings,
        onDidReceiveNotificationResponse: (resp) {
          handleNotificationResponse(resp, isBackground: false);
        },
        onDidReceiveBackgroundNotificationResponse: notificationTapBackground,
      );
      _initialized = true;
    } catch (e) {
      _supported = false;
      debugPrint('NotificationService init skipped: $e');
    }
  }

  static Future<void> handleNotificationResponse(
    NotificationResponse response, {
    required bool isBackground,
  }) async {
    final actionId = response.actionId;
    final payloadRaw = response.payload;
    if (payloadRaw == null || payloadRaw.isEmpty) return;

    Map<String, dynamic> payload;
    try {
      payload = jsonDecode(payloadRaw) as Map<String, dynamic>;
    } catch (_) {
      return;
    }

    final habitId = (payload['habitId'] ?? '').toString();
    final title = (payload['title'] ?? 'To-Done Reminder').toString();
    final body = (payload['body'] ?? 'Time to check in!').toString();

    if (actionId == actionSnooze30m) {
      await instance.scheduleSnooze(
        habitId: habitId,
        title: title,
        body: body,
        duration: const Duration(minutes: 30),
      );
      return;
    }

    if (actionId == actionMarkDone && habitId.isNotEmpty) {
      if (!isBackground && instance.onForegroundMarkDone != null) {
        await instance.onForegroundMarkDone!(habitId);
        return;
      }
      // Background isolate persistence + HomeWidget sync
      await homeWidgetBackgroundCallback(
        Uri.parse('discipline://checkin?habitId=$habitId'),
      );
    }
  }

  void _configureLocalTimezone() {
    final now = DateTime.now();
    final offset = now.timeZoneOffset;
    final tzName = now.timeZoneName.toUpperCase();

    tz.Location? offsetFallback;
    for (final loc in tz.timeZoneDatabase.locations.values) {
      final tzNow = tz.TZDateTime.now(loc);
      if (tzNow.timeZoneOffset != offset) continue;
      offsetFallback ??= loc;
      final abbr = tzNow.timeZoneName.toUpperCase();
      if (abbr == tzName && !loc.name.startsWith('Etc/')) {
        tz.setLocalLocation(loc);
        return;
      }
    }
    tz.setLocalLocation(offsetFallback ?? tz.UTC);
  }

  /// Checks whether Android 12–16 exact alarms (`SCHEDULE_EXACT_ALARM` -> `window=0`) are allowed.
  Future<bool> canScheduleExactAlarms() async {
    await init();
    if (!_supported || !_initialized) return true;
    try {
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      if (android != null) {
        final permitted = await android.canScheduleExactNotifications();
        return permitted ?? true;
      }
    } catch (_) {}
    return true;
  }

  /// Opens Android 14+ system Exact Alarms permission toggle if currently declined.
  Future<bool> requestExactAlarmsPermission() async {
    await init();
    if (!_supported || !_initialized) return false;
    try {
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      if (android != null) {
        final granted = await android.requestExactAlarmsPermission();
        return granted ?? false;
      }
    } catch (e) {
      debugPrint('Exact alarm permission request error: $e');
    }
    return true;
  }

  Future<bool> requestPermissions() async {
    await init();
    if (!_supported || !_initialized) return false;

    try {
      final ios = _plugin.resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin>();
      if (ios != null) {
        final granted = await ios.requestPermissions(
          alert: true,
          badge: true,
          sound: true,
        );
        return granted ?? false;
      }

      final macos = _plugin.resolvePlatformSpecificImplementation<
          MacOSFlutterLocalNotificationsPlugin>();
      if (macos != null) {
        final granted = await macos.requestPermissions(
          alert: true,
          badge: true,
          sound: true,
        );
        return granted ?? false;
      }

      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      if (android != null) {
        final granted = await android.requestNotificationsPermission();
        return granted ?? true;
      }
    } catch (e) {
      debugPrint('Notification permission request failed: $e');
    }
    return false;
  }

  int _slotNotificationId(String habitId, int slot) {
    final base = (habitId.hashCode & 0x0FFFFFFF) % 800000;
    return base * 10 + slot;
  }

  /// Immediately cancels today's pending reminder slot for [habitId] when a habit
  /// hits 100% completion for the day.
  Future<void> cancelHabitTodayNotification(String habitId) async {
    if (!_supported || !_initialized) return;
    try {
      await _plugin.cancel(_slotNotificationId(habitId, 0));
    } catch (_) {}
  }

  /// Schedules a 30-minute snooze notification from a notification action tap.
  Future<void> scheduleSnooze({
    required String habitId,
    required String title,
    required String body,
    Duration duration = const Duration(minutes: 30),
  }) async {
    await init();
    if (!_supported || !_initialized) return;
    final target = DateTime.now().add(duration);
    final exactAllowed = await canScheduleExactAlarms();
    final snoozeId = _snoozeBaseId + (habitId.hashCode & 0x7FFF);
    await _scheduleOneShot(
      id: snoozeId,
      habitId: habitId,
      title: title,
      body: body,
      localDateTime: target,
      exactAllowed: exactAllowed,
    );
  }

  /// Generates adaptive notification copy for a single habit.
  static SmartNotificationCopy buildHabitNotificationCopy(
    Habit habit, {
    DateTime? now,
    int daysAhead = 0,
  }) {
    final today = dateOnly(now ?? DateTime.now());
    final streak = habit.currentStreak(now: today);
    final missed = habit.missedScheduledDays(now: today);
    final doneToday = habit.isCompletedOn(today, now: today);
    final progressToday = habit.progressForDate(today, now: today);
    final rate30 = habit.completionRate30d(now: today);
    final daysSinceCreated =
        today.difference(dateOnly(habit.createdAt.toLocal())).inDays;

    // 1. Quit-habit copy
    if (habit.isQuit) {
      final slippedToday = habit.isSlippedOn(today, now: today);
      if (slippedToday && daysAhead == 0) {
        return SmartNotificationCopy(
          title: 'Reset gently: ${habit.name}',
          body:
              'One slip doesn\'t erase your progress. Tomorrow starts a fresh clean tile.',
          tone: NotificationTone.rescue,
        );
      }
      final projectedClean = slippedToday ? daysAhead : streak + daysAhead;
      if (projectedClean >= 3) {
        return SmartNotificationCopy(
          title: '$projectedClean days clean: ${habit.name}',
          body: 'Your streak is building real strength. Verify today\'s clean day.',
          tone: NotificationTone.momentum,
        );
      }
      return SmartNotificationCopy(
        title: 'Stay strong: ${habit.name}',
        body: habit.description.isNotEmpty
            ? habit.description
            : 'Check in to verify your clean streak today.',
        tone: NotificationTone.steady,
      );
    }

    // 2. Partial numeric/count progress today
    if (daysAhead == 0 &&
        !doneToday &&
        progressToday > 0.0 &&
        progressToday < 1.0) {
      final cur = habit.formattedValue(habit.valueForDate(today));
      final target = habit.formattedValue(habit.targetValue);
      final unit = habit.unit.isEmpty ? '' : ' ${habit.unit}';
      return SmartNotificationCopy(
        title: 'Almost done: ${habit.name}',
        body: 'You\'re already at $cur / $target$unit today — finish strong!',
        tone: NotificationTone.partial,
      );
    }

    final projectedMissed = doneToday
        ? (daysAhead > 1 ? daysAhead - 1 : 0)
        : (missed + daysAhead);

    // 3. Regular / high-momentum habit
    if ((streak >= 3 || (daysSinceCreated >= 5 && rate30 >= 70.0)) &&
        projectedMissed <= 1) {
      final displayStreak = streak >= 3 ? streak : (doneToday ? 1 : streak);
      if (displayStreak >= 14) {
        return SmartNotificationCopy(
          title: '${displayStreak}d streak on ${habit.name}',
          body: 'You\'re unstoppable — one quick tap keeps your chain unbroken.',
          tone: NotificationTone.momentum,
        );
      }
      if (displayStreak >= 3) {
        return SmartNotificationCopy(
          title: 'Protect your ${displayStreak}d streak: ${habit.name}',
          body:
              'You\'ve been super consistent with ${habit.name}. Light up today\'s tile!',
          tone: NotificationTone.momentum,
        );
      }
      return SmartNotificationCopy(
        title: 'Keep the rhythm: ${habit.name}',
        body:
            '${rate30.round()}% consistency lately — keep your momentum rolling today.',
        tone: NotificationTone.momentum,
      );
    }

    // 4. Irregular / neglected habit
    if (projectedMissed >= 5) {
      return SmartNotificationCopy(
        title: 'Fresh start with ${habit.name}',
        body:
            'It\'s been $projectedMissed days — no guilt. Do a tiny 2-minute version today.',
        tone: NotificationTone.rescue,
      );
    }
    if (projectedMissed >= 2) {
      return SmartNotificationCopy(
        title: 'Gentle nudge: ${habit.name}',
        body:
            'You haven\'t logged ${habit.name} for $projectedMissed days. One small win restarts it.',
        tone: NotificationTone.rescue,
      );
    }
    if (daysSinceCreated >= 4 && rate30 < 40.0) {
      return SmartNotificationCopy(
        title: 'Small step for ${habit.name}',
        body:
            'This one\'s been tricky lately — aim for the easiest version today.',
        tone: NotificationTone.rescue,
      );
    }

    // 5. Steady / brand-new habit
    return SmartNotificationCopy(
      title: habit.name,
      body: habit.description.isNotEmpty
          ? habit.description
          : 'Time to check in and light up today\'s tile.',
      tone: NotificationTone.steady,
    );
  }

  /// Builds a smart daily coach summary combining the user's top regular streak
  /// habit AND their most neglected habit (returns null when all habits are done today).
  static SmartNotificationCopy? buildSmartDailyDigest(
    List<Habit> habits, {
    DateTime? now,
    int daysAhead = 0,
  }) {
    final today = dateOnly(now ?? DateTime.now());
    final targetDate = today.add(Duration(days: daysAhead));
    final active = habits
        .where((h) => !h.isArchived && h.deletedAt == null)
        .where((h) => !h.isPausedOn(targetDate))
        .where((h) => h.isScheduledOn(targetDate))
        .toList();

    if (active.isEmpty) return null;

    final pending = daysAhead == 0
        ? active.where((h) => !h.isCompletedOn(today, now: today)).toList()
        : active;

    if (daysAhead == 0 && pending.isEmpty) {
      return null;
    }
    final pool = pending.isNotEmpty ? pending : active;

    Habit? regularHabit;
    var bestMomentumScore = -1;
    for (final h in pool) {
      final streak = h.currentStreak(now: today);
      final rate = h.completionRate30d(now: today).round();
      final isRegular = streak >= 2 || rate >= 65;
      if (isRegular) {
        final score = streak * 10 + rate;
        if (score > bestMomentumScore) {
          bestMomentumScore = score;
          regularHabit = h;
        }
      }
    }

    Habit? neglectedHabit;
    var worstNeglectScore = 0;
    for (final h in pool) {
      if (h.id == regularHabit?.id) continue;
      final missed = h.missedScheduledDays(now: today) +
          (h.isCompletedOn(today, now: today)
              ? (daysAhead > 1 ? daysAhead - 1 : 0)
              : daysAhead);
      final daysSinceCreated =
          today.difference(dateOnly(h.createdAt.toLocal())).inDays;
      final lowRate =
          daysSinceCreated >= 3 && h.completionRate30d(now: today) < 45.0;
      if (missed >= 2 || lowRate) {
        final score = missed * 10 + (lowRate ? 15 : 0);
        if (score > worstNeglectScore) {
          worstNeglectScore = score;
          neglectedHabit = h;
        }
      }
    }

    if (regularHabit != null && neglectedHabit != null) {
      final streak = regularHabit.currentStreak(now: today);
      final missed = neglectedHabit.missedScheduledDays(now: today) +
          (neglectedHabit.isCompletedOn(today, now: today)
              ? (daysAhead > 1 ? daysAhead - 1 : 0)
              : daysAhead);
      final streakLabel = streak >= 2 ? '${streak}d streak on ' : '';
      final awayLabel = missed >= 2 ? ' (${missed}d away)' : '';
      return SmartNotificationCopy(
        title: 'Daily Check-In · ${pool.length} left',
        body:
            'Protect your $streakLabel${regularHabit.name}, and give ${neglectedHabit.name} a tiny restart$awayLabel.',
        tone: NotificationTone.momentum,
      );
    }

    if (neglectedHabit != null) {
      return buildHabitNotificationCopy(
        neglectedHabit,
        now: today,
        daysAhead: daysAhead,
      );
    }

    if (regularHabit != null) {
      return buildHabitNotificationCopy(
        regularHabit,
        now: today,
        daysAhead: daysAhead,
      );
    }

    return SmartNotificationCopy(
      title: 'To-Done Daily Check-In',
      body: pool.length == 1
          ? 'Just ${pool.first.name} left to light up today\'s grid.'
          : '${pool.length} habits waiting — tap one tile to build momentum.',
      tone: NotificationTone.steady,
    );
  }

  /// Computes the next [maxSlots] upcoming local notification datetimes for [habit],
  /// skipping already-completed today, paused rest days, and unscheduled specificDays.
  static List<DateTime> computeUpcomingDates(
    Habit habit, {
    required int hour,
    required int minute,
    required DateTime now,
    int maxSlots = _maxSlotsPerHabit,
  }) {
    final today = dateOnly(now);
    final doneToday = habit.isCompletedOn(today, now: today);
    final results = <DateTime>[];

    for (var dayOffset = 0;
        dayOffset < 21 && results.length < maxSlots;
        dayOffset++) {
      final candidateDay = today.add(Duration(days: dayOffset));
      if (habit.isPausedOn(candidateDay)) continue;
      if (!habit.isScheduledOn(candidateDay)) continue;
      if (dayOffset == 0 && doneToday) continue;

      final candidateDt = DateTime(
        candidateDay.year,
        candidateDay.month,
        candidateDay.day,
        hour,
        minute,
      );
      if (!candidateDt.isAfter(now)) continue;
      results.add(candidateDt);
    }
    return results;
  }

  NotificationDetails _buildNotificationDetails({
    required bool includeHabitActions,
  }) {
    return NotificationDetails(
      android: AndroidNotificationDetails(
        _channelId,
        _channelName,
        channelDescription: _channelDesc,
        icon: 'ic_stat_todone',
        importance: Importance.high,
        priority: Priority.high,
        styleInformation: const BigTextStyleInformation(''),
        actions: includeHabitActions
            ? const <AndroidNotificationAction>[
                AndroidNotificationAction(
                  actionMarkDone,
                  '✓ Mark Done',
                  showsUserInterface: false,
                  cancelNotification: true,
                ),
                AndroidNotificationAction(
                  actionSnooze30m,
                  'Snooze 30m',
                  showsUserInterface: false,
                  cancelNotification: true,
                ),
              ]
            : null,
      ),
      iOS: const DarwinNotificationDetails(
        categoryIdentifier: 'todone_habit_actions',
        presentAlert: true,
        presentBanner: true,
        presentList: true,
        presentBadge: true,
        presentSound: true,
      ),
    );
  }

  /// Syncs rolling exact adaptive reminders for all habits plus Smart Daily Coach.
  Future<void> syncHabitReminders(
    List<Habit> habits, {
    bool smartDigestEnabled = true,
    String smartDigestTime = '20:00',
    bool globalRestActive = false,
  }) async {
    await init();
    if (!_supported || !_initialized) return;

    try {
      await _plugin.cancelAll();
    } catch (_) {}

    if (globalRestActive) return;

    final activeHabits =
        habits.where((h) => !h.isArchived && h.deletedAt == null).toList();
    final habitsWithReminders =
        activeHabits.where((h) => h.reminderTime != null).toList();

    final hasAnySchedule = habitsWithReminders.isNotEmpty ||
        (smartDigestEnabled && activeHabits.isNotEmpty);
    if (hasAnySchedule) {
      await requestPermissions();
    }

    final exactAllowed = await canScheduleExactAlarms();
    final now = DateTime.now();
    final today = dateOnly(now);

    if (habitsWithReminders.isNotEmpty) {
      final slotsPerHabit = (_maxTotalHabitSlots ~/ habitsWithReminders.length)
          .clamp(1, _maxSlotsPerHabit);

      for (final habit in habitsWithReminders) {
        final parts = habit.reminderTime!.split(':');
        if (parts.length != 2) continue;
        final hour = int.tryParse(parts[0]);
        final minute = int.tryParse(parts[1]);
        if (hour == null || minute == null) continue;

        final dates = computeUpcomingDates(
          habit,
          hour: hour,
          minute: minute,
          now: now,
          maxSlots: slotsPerHabit,
        );

        for (var i = 0; i < dates.length; i++) {
          final dt = dates[i];
          final dayOffset = dateOnly(dt).difference(today).inDays;
          final copy = buildHabitNotificationCopy(
            habit,
            now: today,
            daysAhead: dayOffset,
          );
          await _scheduleOneShot(
            id: _slotNotificationId(habit.id, i),
            habitId: habit.id,
            title: copy.title,
            body: copy.body,
            localDateTime: dt,
            exactAllowed: exactAllowed,
          );
        }
      }
    }

    if (smartDigestEnabled && activeHabits.isNotEmpty) {
      final parts = smartDigestTime.split(':');
      final hour = parts.length == 2 ? (int.tryParse(parts[0]) ?? 20) : 20;
      final minute = parts.length == 2 ? (int.tryParse(parts[1]) ?? 0) : 0;

      var scheduledDigestCount = 0;
      for (var dayOffset = 0;
          dayOffset < 10 && scheduledDigestCount < _digestSlots;
          dayOffset++) {
        final d = today.add(Duration(days: dayOffset));
        final dt = DateTime(d.year, d.month, d.day, hour, minute);
        if (!dt.isAfter(now)) continue;

        final copy = buildSmartDailyDigest(
          activeHabits,
          now: today,
          daysAhead: dayOffset,
        );
        if (copy == null) continue;

        await _scheduleOneShot(
          id: _digestBaseId + scheduledDigestCount,
          habitId: '',
          title: copy.title,
          body: copy.body,
          localDateTime: dt,
          exactAllowed: exactAllowed,
        );
        scheduledDigestCount++;
      }
    }
  }

  Future<void> _scheduleOneShot({
    required int id,
    required String habitId,
    required String title,
    required String body,
    required DateTime localDateTime,
    required bool exactAllowed,
  }) async {
    try {
      final scheduled = tz.TZDateTime(
        tz.local,
        localDateTime.year,
        localDateTime.month,
        localDateTime.day,
        localDateTime.hour,
        localDateTime.minute,
      );

      final payload = jsonEncode({
        'habitId': habitId,
        'title': title,
        'body': body,
      });

      await _plugin.zonedSchedule(
        id,
        title,
        body,
        scheduled,
        _buildNotificationDetails(includeHabitActions: habitId.isNotEmpty),
        payload: payload,
        androidScheduleMode: exactAllowed
            ? AndroidScheduleMode.exactAllowWhileIdle
            : AndroidScheduleMode.inexactAllowWhileIdle,
      );
    } catch (e) {
      debugPrint('Failed to schedule notification $id: $e');
    }
  }

  Future<TestNotificationResult> sendTestNotification({
    List<Habit> habits = const [],
  }) async {
    final active =
        habits.where((h) => !h.isArchived && h.deletedAt == null).toList();
    final firstHabit = active.isNotEmpty ? active.first : null;
    final preview = buildSmartDailyDigest(habits) ??
        (firstHabit != null
            ? buildHabitNotificationCopy(firstHabit)
            : const SmartNotificationCopy(
                title: 'To-Done Smart Reminders Active',
                body:
                    'Exact local reminders with ✓ Mark Done and Snooze 30m actions are ready.',
                tone: NotificationTone.steady,
              ));

    final granted = await requestPermissions();
    final exactPermitted = await canScheduleExactAlarms();
    if (!_supported || !_initialized) {
      return TestNotificationResult(
        granted: false,
        exactAlarmsPermitted: exactPermitted,
        preview: preview,
      );
    }
    try {
      final payload = jsonEncode({
        'habitId': firstHabit?.id ?? '',
        'title': preview.title,
        'body': preview.body,
      });
      await _plugin.show(
        _testNotifId,
        preview.title,
        preview.body,
        _buildNotificationDetails(includeHabitActions: firstHabit != null),
        payload: payload,
      );
      return TestNotificationResult(
        granted: granted,
        exactAlarmsPermitted: exactPermitted,
        preview: preview,
      );
    } catch (e) {
      debugPrint('Test notification failed: $e');
      return TestNotificationResult(
        granted: false,
        exactAlarmsPermitted: exactPermitted,
        preview: preview,
      );
    }
  }
}
