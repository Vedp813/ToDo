import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../models/habit.dart';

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
  final SmartNotificationCopy preview;

  const TestNotificationResult({
    required this.granted,
    required this.preview,
  });
}

/// Manages 100% on-device adaptive iOS & Android habit reminder notifications.
///
/// Schedules a rolling multi-day window of behavior-aware local notifications:
/// - Regular / streak habits receive motivating momentum nudges.
/// - Irregular / neglected habits receive warm, zero-guilt rescue nudges.
/// - Completed-today build habits automatically skip today's reminder.
/// - Specific-days schedules only fire on scheduled weekdays.
/// - Optional Smart Daily Coach digest highlights both an active streak and a neglected task.
class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  bool _initialized = false;
  bool _supported = true;

  static const _channelId = 'todone_daily_reminders';
  static const _channelName = 'To-Done Smart Reminders';
  static const _channelDesc =
      'Behavior-aware local nudges tailored to your streaks and neglected habits.';

  static const int _maxSlotsPerHabit = 4;
  static const int _maxTotalHabitSlots = 52; // Keeps total well under iOS 64 limit
  static const int _digestBaseId = 900000;
  static const int _digestSlots = 5;
  static const int _testNotifId = 999999;

  Future<void> init() async {
    if (_initialized || kIsWeb) {
      if (kIsWeb) _supported = false;
      return;
    }

    try {
      tz_data.initializeTimeZones();
      _configureLocalTimezone();

      const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
      const darwinInit = DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      );

      const settings = InitializationSettings(
        android: androidInit,
        iOS: darwinInit,
        macOS: darwinInit,
      );

      await _plugin.initialize(settings);
      _initialized = true;
    } catch (e) {
      // Gracefully disable in unit tests or unsupported desktop hosts.
      _supported = false;
      debugPrint('NotificationService init skipped: $e');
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

  /// Generates adaptive notification copy for a single habit.
  ///
  /// [daysAhead] simulates how many days from [now] this scheduled notification
  /// will fire assuming the user hasn't opened the app yet, so rolling schedules
  /// stay context-aware even when completely offline.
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
          body: 'One slip doesn\'t erase your progress. Tomorrow starts a fresh clean tile.',
          tone: NotificationTone.rescue,
        );
      }
      final projectedClean = slippedToday ? daysAhead : streak + daysAhead;
      if (projectedClean >= 3) {
        return SmartNotificationCopy(
          title: '$projectedClean days clean: ${habit.name}',
          body: 'Your streak is building real strength. Stay steady today.',
          tone: NotificationTone.momentum,
        );
      }
      return SmartNotificationCopy(
        title: 'Stay strong: ${habit.name}',
        body: habit.description.isNotEmpty
            ? habit.description
            : 'Keep your clean streak lit today.',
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

    // Estimate projected missed days if the user doesn't check in before this future slot
    final projectedMissed = doneToday
        ? (daysAhead > 1 ? daysAhead - 1 : 0)
        : (missed + daysAhead);

    // 3. Regular / high-momentum habit (doing it consistently!)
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
          body: 'You\'ve been super consistent with ${habit.name}. Light up today\'s tile!',
          tone: NotificationTone.momentum,
        );
      }
      return SmartNotificationCopy(
        title: 'Keep the rhythm: ${habit.name}',
        body: '${rate30.round()}% consistency lately — keep your momentum rolling today.',
        tone: NotificationTone.momentum,
      );
    }

    // 4. Irregular / neglected habit (haven't done it regularly or missed 2+ days)
    if (projectedMissed >= 5) {
      return SmartNotificationCopy(
        title: 'Fresh start with ${habit.name}',
        body: 'It\'s been $projectedMissed days — no guilt. Do a tiny 2-minute version today.',
        tone: NotificationTone.rescue,
      );
    }
    if (projectedMissed >= 2) {
      return SmartNotificationCopy(
        title: 'Gentle nudge: ${habit.name}',
        body: 'You haven\'t logged ${habit.name} for $projectedMissed days. One small win restarts it.',
        tone: NotificationTone.rescue,
      );
    }
    if (daysSinceCreated >= 4 && rate30 < 40.0) {
      return SmartNotificationCopy(
        title: 'Small step for ${habit.name}',
        body: 'This one\'s been tricky lately — aim for the easiest version today.',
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
        .where((h) => h.isScheduledOn(targetDate))
        .toList();

    if (active.isEmpty) return null;

    // On day 0, only remind about build habits not yet completed today
    final pending = daysAhead == 0
        ? active.where((h) => !h.isQuit && !h.isCompletedOn(today, now: today)).toList()
        : active.where((h) => !h.isQuit).toList();

    if (daysAhead == 0 && pending.isEmpty) {
      return null; // Already finished everything today!
    }
    final pool = pending.isNotEmpty ? pending : active;

    // Identify strongest regular habit (streak >= 2 or high 30d rate)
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

    // Identify most neglected / irregular habit (different from regularHabit)
    Habit? neglectedHabit;
    var worstNeglectScore = 0;
    for (final h in pool) {
      if (h.id == regularHabit?.id) continue;
      final missed = h.missedScheduledDays(now: today) +
          (h.isCompletedOn(today, now: today) ? (daysAhead > 1 ? daysAhead - 1 : 0) : daysAhead);
      final daysSinceCreated =
          today.difference(dateOnly(h.createdAt.toLocal())).inDays;
      final lowRate = daysSinceCreated >= 3 && h.completionRate30d(now: today) < 45.0;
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
  /// skipping already-completed today (for build habits) and respecting specificDays.
  static List<DateTime> computeUpcomingDates(
    Habit habit, {
    required int hour,
    required int minute,
    required DateTime now,
    int maxSlots = _maxSlotsPerHabit,
  }) {
    final today = dateOnly(now);
    final doneToday = !habit.isQuit && habit.isCompletedOn(today, now: today);
    final results = <DateTime>[];

    for (var dayOffset = 0; dayOffset < 21 && results.length < maxSlots; dayOffset++) {
      final candidateDay = today.add(Duration(days: dayOffset));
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

  NotificationDetails get _notificationDetails => const NotificationDetails(
        android: AndroidNotificationDetails(
          _channelId,
          _channelName,
          channelDescription: _channelDesc,
          importance: Importance.high,
          priority: Priority.high,
          styleInformation: BigTextStyleInformation(''),
        ),
        iOS: DarwinNotificationDetails(
          presentAlert: true,
          presentBanner: true,
          presentList: true,
          presentBadge: true,
          presentSound: true,
        ),
      );

  /// Syncs rolling adaptive reminders for all habits plus the optional Smart Daily Coach digest.
  Future<void> syncHabitReminders(
    List<Habit> habits, {
    bool smartDigestEnabled = true,
    String smartDigestTime = '20:00',
  }) async {
    await init();
    if (!_supported || !_initialized) return;

    final activeHabits =
        habits.where((h) => !h.isArchived && h.deletedAt == null).toList();
    final habitsWithReminders =
        activeHabits.where((h) => h.reminderTime != null).toList();

    final hasAnySchedule =
        habitsWithReminders.isNotEmpty || (smartDigestEnabled && activeHabits.isNotEmpty);
    if (hasAnySchedule) {
      await requestPermissions();
    }

    // Cancel all old scheduled notifications cleanly so archived/deleted/completed
    // habits never leave orphaned alarms behind.
    try {
      await _plugin.cancelAll();
    } catch (_) {}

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
            title: copy.title,
            body: copy.body,
            localDateTime: dt,
          );
        }
      }
    }

    // Schedule rolling Smart Daily Coach Digest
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
          title: copy.title,
          body: copy.body,
          localDateTime: dt,
        );
        scheduledDigestCount++;
      }
    }
  }

  Future<void> _scheduleOneShot({
    required int id,
    required String title,
    required String body,
    required DateTime localDateTime,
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

      await _plugin.zonedSchedule(
        id,
        title,
        body,
        scheduled,
        _notificationDetails,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    } catch (e) {
      debugPrint('Failed to schedule notification $id: $e');
    }
  }

  /// Sends an immediate personalized test notification built from the user's real habits
  /// so they can verify permissions and preview their adaptive nudge copy right away.
  Future<TestNotificationResult> sendTestNotification({
    List<Habit> habits = const [],
  }) async {
    final preview = buildSmartDailyDigest(habits) ??
        (habits.where((h) => !h.isArchived && h.deletedAt == null).isNotEmpty
            ? buildHabitNotificationCopy(
                habits.firstWhere((h) => !h.isArchived && h.deletedAt == null),
              )
            : const SmartNotificationCopy(
                title: 'To-Done Smart Reminders Active',
                body:
                    'You\'ll get momentum boosts for regular habits and gentle nudges for neglected ones.',
                tone: NotificationTone.steady,
              ));

    final granted = await requestPermissions();
    if (!_supported || !_initialized) {
      return TestNotificationResult(granted: false, preview: preview);
    }
    try {
      await _plugin.show(
        _testNotifId,
        preview.title,
        preview.body,
        _notificationDetails,
      );
      return TestNotificationResult(granted: granted, preview: preview);
    } catch (e) {
      debugPrint('Test notification failed: $e');
      return TestNotificationResult(granted: false, preview: preview);
    }
  }
}
