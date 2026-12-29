import 'package:flutter/material.dart';
import '../theme/habit_catalog.dart';

enum TrackingType { boolean, count, measurement }

enum HabitMode { build, quit }

enum FrequencyType { daily, weekly, specificDays }

enum DashboardLayout { classic, compact, weekly }

/// Distinguishes standard progress logs from compassionate Streak Shields,
/// intentional Rest/Sick/Travel days, and Quit-habit Slips.
enum EntryKind { progress, shield, rest, slip }

String formatDateKey(DateTime date) {
  final y = date.year.toString().padLeft(4, '0');
  final m = date.month.toString().padLeft(2, '0');
  final d = date.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
}

DateTime parseDateKey(String key) {
  final parts = key.split('-');
  return DateTime(
    int.parse(parts[0]),
    int.parse(parts[1]),
    int.parse(parts[2]),
  );
}

DateTime dateOnly(DateTime dt) => DateTime(dt.year, dt.month, dt.day);

class HabitEntry {
  final String id;
  final String habitId;
  final String date; // YYYY-MM-DD
  final double value;
  final EntryKind entryKind;
  final String? triggerTag;
  final String? note;
  final DateTime? deletedAt;
  final DateTime updatedAt;
  final int syncSeq;

  const HabitEntry({
    required this.id,
    required this.habitId,
    required this.date,
    required this.value,
    this.entryKind = EntryKind.progress,
    this.triggerTag,
    this.note,
    this.deletedAt,
    required this.updatedAt,
    this.syncSeq = 0,
  });

  HabitEntry copyWith({
    double? value,
    EntryKind? entryKind,
    String? triggerTag,
    bool clearTriggerTag = false,
    String? note,
    bool clearNote = false,
    DateTime? deletedAt,
    DateTime? updatedAt,
    int? syncSeq,
  }) {
    return HabitEntry(
      id: id,
      habitId: habitId,
      date: date,
      value: value ?? this.value,
      entryKind: entryKind ?? this.entryKind,
      triggerTag: clearTriggerTag ? null : (triggerTag ?? this.triggerTag),
      note: clearNote ? null : (note ?? this.note),
      deletedAt: deletedAt ?? this.deletedAt,
      updatedAt: updatedAt ?? this.updatedAt,
      syncSeq: syncSeq ?? this.syncSeq,
    );
  }

  static EntryKind parseEntryKind(String? raw) {
    switch (raw) {
      case 'shield':
        return EntryKind.shield;
      case 'rest':
        return EntryKind.rest;
      case 'slip':
        return EntryKind.slip;
      default:
        return EntryKind.progress;
    }
  }

  static String serializeEntryKind(EntryKind k) => k.name;

  factory HabitEntry.fromJson(Map<String, dynamic> json) {
    return HabitEntry(
      id: (json['id'] ?? '${json['habit_id']}_${json['date']}') as String,
      habitId: (json['habit_id'] ?? '') as String,
      date: (json['date'] ?? json['entry_date'] ?? '') as String,
      value: (json['value'] as num?)?.toDouble() ?? 0.0,
      entryKind: parseEntryKind(json['entry_kind'] as String?),
      triggerTag: json['trigger_tag'] as String?,
      note: json['note'] as String?,
      deletedAt: json['deleted_at'] != null
          ? DateTime.tryParse(json['deleted_at'] as String)?.toUtc()
          : null,
      updatedAt: json['updated_at'] != null
          ? DateTime.parse(json['updated_at'] as String).toUtc()
          : DateTime.now().toUtc(),
      syncSeq: (json['sync_seq'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'habit_id': habitId,
        'date': date,
        'value': value,
        'entry_kind': serializeEntryKind(entryKind),
        if (triggerTag != null) 'trigger_tag': triggerTag,
        'note': note,
        if (deletedAt != null) 'deleted_at': deletedAt!.toUtc().toIso8601String(),
        'updated_at': updatedAt.toUtc().toIso8601String(),
        'sync_seq': syncSeq,
      };
}

/// Supported Android Health Connect metrics for zero-effort auto-tracking.
class HealthMetricCatalog {
  static const List<({String id, String label, String defaultUnit, double defaultTarget})> metrics = [
    (id: 'steps', label: 'Steps', defaultUnit: 'steps', defaultTarget: 8000),
    (id: 'exercise_minutes', label: 'Exercise Time', defaultUnit: 'mins', defaultTarget: 30),
    (id: 'hydration_liters', label: 'Hydration', defaultUnit: 'L', defaultTarget: 2.5),
    (id: 'sleep_hours', label: 'Sleep Duration', defaultUnit: 'hrs', defaultTarget: 7.5),
    (id: 'mindfulness_minutes', label: 'Mindfulness', defaultUnit: 'mins', defaultTarget: 15),
  ];

  static String labelFor(String? id) {
    for (final m in metrics) {
      if (m.id == id) return m.label;
    }
    return 'None';
  }
}

class Habit {
  final String id;
  final String name;
  final String description;
  final String icon;
  final String colorHex;
  final TrackingType trackingType;
  final HabitMode habitMode;
  final double targetValue;
  final String unit;
  final FrequencyType frequencyType;
  final int frequencyTarget;
  final List<int> frequencyDays; // 1=Mon .. 7=Sun
  final String category;
  final String? reminderTime; // "HH:MM"
  final DateTime? quitStartedAt;
  final DateTime? lastSlipAt;
  final int streakShields; // 0..3 earned shields
  final int lastShieldMilestone; // highest 7-day milestone already credited
  final String? pausedUntil; // YYYY-MM-DD intentional Rest Mode end date
  final String? healthMetric; // optional Health Connect metric id
  final int sortOrder;
  final bool isArchived;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;
  final int syncSeq;
  final Map<String, HabitEntry> entries;

  const Habit({
    required this.id,
    required this.name,
    this.description = '',
    this.icon = 'bolt',
    this.colorHex = '#8B5CF6',
    this.trackingType = TrackingType.boolean,
    this.habitMode = HabitMode.build,
    this.targetValue = 1.0,
    this.unit = '',
    this.frequencyType = FrequencyType.daily,
    this.frequencyTarget = 7,
    this.frequencyDays = const [1, 2, 3, 4, 5, 6, 7],
    this.category = 'General',
    this.reminderTime,
    this.quitStartedAt,
    this.lastSlipAt,
    this.streakShields = 0,
    this.lastShieldMilestone = 0,
    this.pausedUntil,
    this.healthMetric,
    this.sortOrder = 0,
    this.isArchived = false,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
    this.syncSeq = 0,
    this.entries = const {},
  });

  Color get color => HabitCatalog.parseColor(colorHex);
  IconData get iconData => HabitCatalog.iconFor(icon);
  bool get hasEmojiIcon => icon.startsWith('emoji:') && icon.length > 6;
  String? get emojiGlyph => hasEmojiIcon ? icon.substring(6) : null;
  bool get isQuit => habitMode == HabitMode.quit;

  /// Effective anchor timestamp for the live Quit-Habit elapsed clean clock.
  DateTime get cleanAnchorUtc =>
      (lastSlipAt ?? quitStartedAt ?? createdAt).toUtc();

  /// Live elapsed clean duration for Quit Bad Habit mode.
  Duration cleanElapsed({DateTime? now}) {
    final currentUtc = (now ?? DateTime.now()).toUtc();
    final diff = currentUtc.difference(cleanAnchorUtc);
    return diff.isNegative ? Duration.zero : diff;
  }

  /// Formats live clean duration as `"14d 06h 22m clean"` (or `"0d 04h 12m clean"`).
  String formattedCleanTimer({DateTime? now}) {
    final dur = cleanElapsed(now: now);
    final days = dur.inDays;
    final hours = (dur.inHours % 24).toString().padLeft(2, '0');
    final mins = (dur.inMinutes % 60).toString().padLeft(2, '0');
    return '${days}d ${hours}h ${mins}m clean';
  }

  bool isScheduledOn(DateTime day) {
    if (isQuit || frequencyType != FrequencyType.specificDays) return true;
    return frequencyDays.contains(day.weekday);
  }

  HabitEntry? entryForDate(DateTime day) {
    final e = entries[formatDateKey(day)];
    if (e != null && e.deletedAt != null) return null;
    return e;
  }

  bool isShieldedOn(DateTime day) {
    final e = entryForDate(day);
    return e != null && e.entryKind == EntryKind.shield;
  }

  bool isPausedOn(DateTime day) {
    final d = dateOnly(day);
    final e = entryForDate(d);
    if (e != null) {
      if (e.entryKind == EntryKind.rest) return true;
      if (e.entryKind == EntryKind.progress && e.value > 0) return false;
    }
    if (pausedUntil != null && pausedUntil!.length == 10) {
      try {
        final until = parseDateKey(pausedUntil!);
        final createdLocal = dateOnly(createdAt.toLocal());
        if (!d.isBefore(createdLocal) && !d.isAfter(until)) {
          return true;
        }
      } catch (_) {}
    }
    return false;
  }

  bool isSlippedOn(DateTime day, {DateTime? now}) {
    if (!isQuit) return false;
    final today = dateOnly(now ?? DateTime.now());
    final d = dateOnly(day);
    if (d.isAfter(today)) return false;
    final e = entryForDate(d);
    if (e == null) return false;
    return e.entryKind == EntryKind.slip || e.value >= 1.0;
  }

  /// For Quit habits:
  /// - Past days since quit start without a slip are completed clean days.
  /// - Today is NOT prematurely pre-checked at 1 PM on creation; today is completed
  ///   only once the user explicitly verifies today as a Clean Day (`value == 0` with `EntryKind.progress`).
  bool isVerifiedCleanOn(DateTime day, {DateTime? now}) {
    if (!isQuit) return false;
    final today = dateOnly(now ?? DateTime.now());
    final d = dateOnly(day);
    if (d.isAfter(today)) return false;
    final start = dateOnly((quitStartedAt ?? createdAt).toLocal());
    if (d.isBefore(start)) return false;
    if (isSlippedOn(d, now: today)) return false;

    if (d.isBefore(today)) {
      return !isPausedOn(d);
    }
    // d == today: requires explicit evening/daily clean check-in entry
    final e = entryForDate(today);
    return e != null && e.entryKind == EntryKind.progress && e.value < 1.0;
  }

  double valueForDate(DateTime day) {
    final entry = entryForDate(day);
    return entry?.value ?? 0.0;
  }

  /// Returns progress ratio for heatmap rendering:
  /// - `1.0`: Completed build day or Verified Clean quit day
  /// - `0.0 < p < 1.0`: Partial count/measurement progress
  /// - `-1.0`: Quit habit slip day
  /// - `-0.5`: Streak Shield freeze day
  /// - `-0.25`: Intentional Rest / Pause day
  /// - `0.0`: Empty / Clean-so-far unverified today / Future
  double progressForDate(DateTime day, {DateTime? now}) {
    final today = dateOnly(now ?? DateTime.now());
    final d = dateOnly(day);
    if (d.isAfter(today)) return 0.0;

    if (isShieldedOn(d)) return -0.5;

    if (isQuit) {
      if (isSlippedOn(d, now: today)) return -1.0;
      if (isPausedOn(d)) return -0.25;
      if (isVerifiedCleanOn(d, now: today)) return 1.0;
      return 0.0;
    }

    final entry = entryForDate(d);
    if (entry != null && entry.entryKind == EntryKind.progress && entry.value > 0) {
      if (targetValue <= 0) return 1.0;
      return (entry.value / targetValue).clamp(0.0, 1.0);
    }

    if (isPausedOn(d)) return -0.25;
    return 0.0;
  }

  bool isCompletedOn(DateTime day, {DateTime? now}) {
    return progressForDate(day, now: now) >= 1.0;
  }

  /// Whether [day] bridges a streak without breaking it (Streak Shield, Rest Mode,
  /// or unscheduled weekday on a specific-days habit).
  bool _bridgesStreakOn(DateTime day, DateTime today) {
    if (isShieldedOn(day) || isPausedOn(day)) return true;
    if (!isQuit && frequencyType == FrequencyType.specificDays && !isScheduledOn(day)) {
      return true;
    }
    return false;
  }

  int daysSinceLastCompletion({DateTime? now}) {
    final today = dateOnly(now ?? DateTime.now());
    final earliest = _earliestDate(today);
    var probe = today;
    while (!probe.isBefore(earliest)) {
      if (isCompletedOn(probe, now: today)) {
        return today.difference(probe).inDays;
      }
      probe = probe.subtract(const Duration(days: 1));
    }
    final created = dateOnly(createdAt.toLocal());
    final diff = today.difference(created).inDays;
    return diff < 0 ? 0 : diff;
  }

  int missedScheduledDays({DateTime? now}) {
    if (isQuit) return 0;
    final today = dateOnly(now ?? DateTime.now());
    final earliest = _earliestDate(today);
    if (isCompletedOn(today, now: today) || isPausedOn(today)) return 0;

    var missed = 0;
    var probe = today.subtract(const Duration(days: 1));
    while (!probe.isBefore(earliest)) {
      if (isCompletedOn(probe, now: today) || isShieldedOn(probe)) {
        break;
      }
      if (!isPausedOn(probe) && isScheduledOn(probe)) {
        missed++;
      }
      probe = probe.subtract(const Duration(days: 1));
    }
    return missed;
  }

  Habit copyWith({
    String? name,
    String? description,
    String? icon,
    String? colorHex,
    TrackingType? trackingType,
    HabitMode? habitMode,
    double? targetValue,
    String? unit,
    FrequencyType? frequencyType,
    int? frequencyTarget,
    List<int>? frequencyDays,
    String? category,
    String? reminderTime,
    bool clearReminder = false,
    DateTime? quitStartedAt,
    DateTime? lastSlipAt,
    bool clearLastSlipAt = false,
    int? streakShields,
    int? lastShieldMilestone,
    String? pausedUntil,
    bool clearPausedUntil = false,
    String? healthMetric,
    bool clearHealthMetric = false,
    int? sortOrder,
    bool? isArchived,
    DateTime? updatedAt,
    DateTime? deletedAt,
    int? syncSeq,
    Map<String, HabitEntry>? entries,
  }) {
    return Habit(
      id: id,
      name: name ?? this.name,
      description: description ?? this.description,
      icon: icon ?? this.icon,
      colorHex: colorHex ?? this.colorHex,
      trackingType: trackingType ?? this.trackingType,
      habitMode: habitMode ?? this.habitMode,
      targetValue: targetValue ?? this.targetValue,
      unit: unit ?? this.unit,
      frequencyType: frequencyType ?? this.frequencyType,
      frequencyTarget: frequencyTarget ?? this.frequencyTarget,
      frequencyDays: frequencyDays ?? this.frequencyDays,
      category: category ?? this.category,
      reminderTime: clearReminder ? null : (reminderTime ?? this.reminderTime),
      quitStartedAt: quitStartedAt ?? this.quitStartedAt,
      lastSlipAt: clearLastSlipAt ? null : (lastSlipAt ?? this.lastSlipAt),
      streakShields: (streakShields ?? this.streakShields).clamp(0, 3),
      lastShieldMilestone: lastShieldMilestone ?? this.lastShieldMilestone,
      pausedUntil: clearPausedUntil ? null : (pausedUntil ?? this.pausedUntil),
      healthMetric: clearHealthMetric ? null : (healthMetric ?? this.healthMetric),
      sortOrder: sortOrder ?? this.sortOrder,
      isArchived: isArchived ?? this.isArchived,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
      syncSeq: syncSeq ?? this.syncSeq,
      entries: entries ?? this.entries,
    );
  }

  int currentStreak({DateTime? now}) {
    final today = dateOnly(now ?? DateTime.now());
    final earliest = _earliestDate(today);

    if (isQuit) {
      if (isSlippedOn(today, now: today)) return 0;
      var streak = isVerifiedCleanOn(today, now: today) ? 1 : 0;
      var probe = today.subtract(const Duration(days: 1));
      while (!probe.isBefore(earliest)) {
        if (isVerifiedCleanOn(probe, now: today)) {
          streak++;
          probe = probe.subtract(const Duration(days: 1));
        } else if (isPausedOn(probe) || isShieldedOn(probe)) {
          probe = probe.subtract(const Duration(days: 1));
        } else {
          break;
        }
      }
      return streak;
    }

    if (frequencyType == FrequencyType.weekly) {
      final target = frequencyTarget.clamp(1, 7);
      final currentWeekStart = today.subtract(Duration(days: today.weekday - 1));
      var streak = 0;

      var c = currentWeekStart.isBefore(earliest) ? earliest : currentWeekStart;
      while (!c.isAfter(today)) {
        if (isCompletedOn(c, now: today)) streak++;
        c = c.add(const Duration(days: 1));
      }

      var weekStart = currentWeekStart.subtract(const Duration(days: 7));
      while (!weekStart.add(const Duration(days: 6)).isBefore(earliest)) {
        final weekEnd = weekStart.add(const Duration(days: 6));
        final effectiveStart = weekStart.isBefore(earliest) ? earliest : weekStart;
        var done = 0;
        var bridged = 0;
        var cursor = effectiveStart;
        while (!cursor.isAfter(weekEnd)) {
          if (isCompletedOn(cursor, now: today)) {
            done++;
          } else if (isShieldedOn(cursor) || isPausedOn(cursor)) {
            bridged++;
          }
          cursor = cursor.add(const Duration(days: 1));
        }
        final daysAvailable =
            (weekEnd.difference(effectiveStart).inDays + 1 - bridged).clamp(0, 7);
        final requiredForWeek = target > daysAvailable ? daysAvailable : target;
        if (done >= requiredForWeek) {
          streak += done;
          weekStart = weekStart.subtract(const Duration(days: 7));
        } else {
          break;
        }
      }
      return streak;
    }

    var probe = today;
    if (!isCompletedOn(today, now: today)) {
      probe = today.subtract(const Duration(days: 1));
    }

    var streak = 0;
    while (!probe.isBefore(earliest)) {
      if (isCompletedOn(probe, now: today)) {
        streak++;
      } else if (_bridgesStreakOn(probe, today)) {
        // Streak Shield, Rest Mode, or unscheduled weekday bridges the streak!
      } else {
        break;
      }
      probe = probe.subtract(const Duration(days: 1));
    }
    return streak;
  }

  int bestStreak({DateTime? now}) {
    final today = dateOnly(now ?? DateTime.now());
    final earliest = _earliestDate(today);

    if (!isQuit && frequencyType == FrequencyType.weekly) {
      final target = frequencyTarget.clamp(1, 7);
      final firstWeekStart =
          earliest.subtract(Duration(days: earliest.weekday - 1));
      final currentWeekStart = today.subtract(Duration(days: today.weekday - 1));
      var best = 0;
      var running = 0;
      var weekStart = firstWeekStart;
      while (!weekStart.isAfter(currentWeekStart)) {
        final rawEnd = weekStart.add(const Duration(days: 6));
        final weekEnd = rawEnd.isAfter(today) ? today : rawEnd;
        final effectiveStart = weekStart.isBefore(earliest) ? earliest : weekStart;
        var done = 0;
        var bridged = 0;
        var cursor = effectiveStart;
        while (!cursor.isAfter(weekEnd)) {
          if (isCompletedOn(cursor, now: today)) {
            done++;
          } else if (isShieldedOn(cursor) || isPausedOn(cursor)) {
            bridged++;
          }
          cursor = cursor.add(const Duration(days: 1));
        }
        final isCurrentWeek = weekStart == currentWeekStart;
        final daysAvailable =
            (weekEnd.difference(effectiveStart).inDays + 1 - bridged).clamp(0, 7);
        final requiredForWeek = target > daysAvailable ? daysAvailable : target;
        if (isCurrentWeek) {
          if (running + done > best) best = running + done;
        } else if (done >= requiredForWeek) {
          running += done;
          if (running > best) best = running;
        } else {
          if (done > best) best = done;
          running = 0;
        }
        weekStart = weekStart.add(const Duration(days: 7));
      }
      return best;
    }

    var best = 0;
    var running = 0;
    var cursor = earliest;
    while (!cursor.isAfter(today)) {
      if (isCompletedOn(cursor, now: today)) {
        running++;
        if (running > best) best = running;
      } else if (cursor == today && isQuit && !isSlippedOn(today, now: today)) {
        // Unverified clean-so-far today does not break best streak
      } else if (_bridgesStreakOn(cursor, today)) {
        // Shield / Rest / Unscheduled day bridges streak
      } else {
        running = 0;
      }
      cursor = cursor.add(const Duration(days: 1));
    }
    return best;
  }

  int totalCompletions({DateTime? now}) {
    final today = dateOnly(now ?? DateTime.now());
    final earliest = _earliestDate(today);
    var count = 0;
    var cursor = earliest;
    while (!cursor.isAfter(today)) {
      if (isCompletedOn(cursor, now: today)) count++;
      cursor = cursor.add(const Duration(days: 1));
    }
    return count;
  }

  double completionRate30d({DateTime? now}) {
    final today = dateOnly(now ?? DateTime.now());
    final earliest = _earliestDate(today);
    final thirtyAgo = today.subtract(const Duration(days: 29));
    final start = earliest.isAfter(thirtyAgo) ? earliest : thirtyAgo;

    if (isQuit) {
      var cleanDays = 0;
      var evaluatedDays = 0;
      var cursor = start;
      while (!cursor.isAfter(today)) {
        if (!isPausedOn(cursor)) {
          if (cursor.isBefore(today)) {
            evaluatedDays++;
            if (!isSlippedOn(cursor, now: today)) cleanDays++;
          } else if (isSlippedOn(today, now: today)) {
            evaluatedDays++;
          } else if (isVerifiedCleanOn(today, now: today)) {
            evaluatedDays++;
            cleanDays++;
          }
        }
        cursor = cursor.add(const Duration(days: 1));
      }
      if (evaluatedDays <= 0) return 100.0;
      return ((cleanDays / evaluatedDays) * 100.0).clamp(0.0, 100.0);
    }

    var done = 0;
    var scheduledDays = 0;
    var activeWindowDays = 0;
    var cursor = start;
    while (!cursor.isAfter(today)) {
      final completed = isCompletedOn(cursor, now: today);
      final pausedOrShielded = isPausedOn(cursor) || isShieldedOn(cursor);
      if (completed) done++;
      if (!pausedOrShielded || completed) {
        activeWindowDays++;
        if (isScheduledOn(cursor)) scheduledDays++;
      }
      cursor = cursor.add(const Duration(days: 1));
    }

    if (activeWindowDays <= 0) return done > 0 ? 100.0 : 0.0;
    if (frequencyType == FrequencyType.specificDays) {
      if (scheduledDays <= 0) return done > 0 ? 100.0 : 0.0;
      return ((done / scheduledDays) * 100.0).clamp(0.0, 100.0);
    }
    if (frequencyType == FrequencyType.weekly) {
      final expected = (activeWindowDays / 7.0) * frequencyTarget.clamp(1, 7);
      if (expected <= 0) return 0.0;
      return ((done / expected) * 100.0).clamp(0.0, 100.0);
    }
    return ((done / activeWindowDays) * 100.0).clamp(0.0, 100.0);
  }

  Map<int, int> weekdayBreakdown({DateTime? now}) {
    final today = dateOnly(now ?? DateTime.now());
    final earliest = _earliestDate(today);
    final counts = {1: 0, 2: 0, 3: 0, 4: 0, 5: 0, 6: 0, 7: 0};
    var cursor = earliest;
    while (!cursor.isAfter(today)) {
      if (isCompletedOn(cursor, now: today)) {
        counts[cursor.weekday] = (counts[cursor.weekday] ?? 0) + 1;
      }
      cursor = cursor.add(const Duration(days: 1));
    }
    return counts;
  }

  List<int> weeklyCompletions({DateTime? now}) {
    final today = dateOnly(now ?? DateTime.now());
    final currentWeekStart = today.subtract(Duration(days: today.weekday - 1));
    final result = <int>[];
    for (var w = 7; w >= 0; w--) {
      final wStart = currentWeekStart.subtract(Duration(days: w * 7));
      final wEndRaw = wStart.add(const Duration(days: 6));
      final wEnd = wEndRaw.isAfter(today) ? today : wEndRaw;
      var done = 0;
      var c = wStart;
      while (!c.isAfter(wEnd)) {
        if (isCompletedOn(c, now: today)) done++;
        c = c.add(const Duration(days: 1));
      }
      result.add(done);
    }
    return result;
  }

  DateTime _earliestDate(DateTime today) {
    var earliest = dateOnly((quitStartedAt ?? createdAt).toLocal());
    for (final k in entries.keys) {
      try {
        final d = parseDateKey(k);
        if (d.isBefore(earliest)) earliest = d;
      } catch (_) {}
    }
    final minWindow = today.subtract(const Duration(days: 364));
    return earliest.isBefore(minWindow) ? minWindow : earliest;
  }

  String formattedGoalSummary() {
    if (isQuit) return 'Abstinence · Live clean timer';
    if (trackingType == TrackingType.boolean) {
      if (frequencyType == FrequencyType.weekly) {
        return '$frequencyTarget× per week';
      }
      if (frequencyType == FrequencyType.specificDays) {
        return '${frequencyDays.length} days / week';
      }
      return 'Daily goal';
    }
    final formattedTarget = formattedValue(targetValue);
    final u = unit.isEmpty ? '' : ' $unit';
    return '$formattedTarget$u / day';
  }

  /// Compact live progress summary for Weekly Strip & Compact Bento parity (e.g. `"1 / 8 glasses"`).
  String formattedTodayProgressSummary({DateTime? now, bool ultraCompact = false}) {
    final today = dateOnly(now ?? DateTime.now());
    if (isQuit) {
      if (isSlippedOn(today, now: today)) return 'Slip logged today';
      if (isVerifiedCleanOn(today, now: today)) return 'Verified clean today';
      return ultraCompact ? formattedCleanTimer(now: now) : '${formattedCleanTimer(now: now)} · Clean so far';
    }
    if (trackingType == TrackingType.count ||
        trackingType == TrackingType.measurement) {
      final cur = formattedValue(valueForDate(today));
      final target = formattedValue(targetValue);
      if (ultraCompact) {
        final streak = currentStreak(now: today);
        return '$cur/$target · ${streak}d streak';
      }
      final u = unit.isEmpty ? '' : ' $unit';
      return '$cur / $target$u';
    }
    if (ultraCompact) {
      final streak = currentStreak(now: today);
      return '${streak}d streak';
    }
    return formattedGoalSummary();
  }

  String formattedValue(double val) {
    if (val == val.roundToDouble()) return val.toInt().toString();
    return val.toStringAsFixed(1);
  }

  static TrackingType _parseTracking(String? raw) {
    switch (raw) {
      case 'count':
        return TrackingType.count;
      case 'measurement':
        return TrackingType.measurement;
      default:
        return TrackingType.boolean;
    }
  }

  static String _serializeTracking(TrackingType t) => t.name;

  static HabitMode _parseMode(String? raw) =>
      raw == 'quit' ? HabitMode.quit : HabitMode.build;

  static FrequencyType _parseFreq(String? raw) {
    switch (raw) {
      case 'weekly':
        return FrequencyType.weekly;
      case 'specific_days':
        return FrequencyType.specificDays;
      default:
        return FrequencyType.daily;
    }
  }

  static String _serializeFreq(FrequencyType f) {
    switch (f) {
      case FrequencyType.weekly:
        return 'weekly';
      case FrequencyType.specificDays:
        return 'specific_days';
      case FrequencyType.daily:
        return 'daily';
    }
  }

  factory Habit.fromJson(Map<String, dynamic> json) {
    final mode = _parseMode(json['habit_mode'] as String?);
    final entriesMap = <String, HabitEntry>{};
    final rawEntries = json['entries'];
    if (rawEntries is List) {
      for (final item in rawEntries) {
        if (item is Map<String, dynamic>) {
          var e = HabitEntry.fromJson(item);
          // Legacy backward-compatibility: value >= 1 on quit habit without explicit entry_kind is a slip
          if (mode == HabitMode.quit &&
              item['entry_kind'] == null &&
              e.value >= 1.0) {
            e = e.copyWith(entryKind: EntryKind.slip);
          }
          entriesMap[e.date] = e;
        }
      }
    } else if (rawEntries is Map<String, dynamic>) {
      rawEntries.forEach((k, v) {
        if (v is Map<String, dynamic>) {
          var e = HabitEntry.fromJson(v);
          if (mode == HabitMode.quit &&
              v['entry_kind'] == null &&
              e.value >= 1.0) {
            e = e.copyWith(entryKind: EntryKind.slip);
          }
          entriesMap[k] = e;
        }
      });
    }

    final rawDays = json['frequency_days'];
    List<int> days = const [1, 2, 3, 4, 5, 6, 7];
    if (rawDays is List) {
      days = rawDays.map((e) => (e as num).toInt()).toList();
    }

    final createdAt = json['created_at'] != null
        ? DateTime.parse(json['created_at'] as String).toUtc()
        : DateTime.now().toUtc();

    return Habit(
      id: (json['id'] ?? '') as String,
      name: (json['name'] ?? 'Habit') as String,
      description: (json['description'] ?? '') as String,
      icon: (json['icon'] ?? 'bolt') as String,
      colorHex: (json['color'] ?? '#8B5CF6') as String,
      trackingType: _parseTracking(json['tracking_type'] as String?),
      habitMode: mode,
      targetValue: (json['target_value'] as num?)?.toDouble() ?? 1.0,
      unit: (json['unit'] ?? '') as String,
      frequencyType: _parseFreq(json['frequency_type'] as String?),
      frequencyTarget: (json['frequency_target'] as num?)?.toInt() ?? 7,
      frequencyDays: days.isEmpty ? const [1, 2, 3, 4, 5, 6, 7] : days,
      category: (json['category'] ?? 'General') as String,
      reminderTime: json['reminder_time'] as String?,
      quitStartedAt: json['quit_started_at'] != null
          ? DateTime.tryParse(json['quit_started_at'] as String)?.toUtc()
          : (mode == HabitMode.quit ? createdAt : null),
      lastSlipAt: json['last_slip_at'] != null
          ? DateTime.tryParse(json['last_slip_at'] as String)?.toUtc()
          : null,
      streakShields: ((json['streak_shields'] as num?)?.toInt() ?? 0).clamp(0, 3),
      lastShieldMilestone:
          (json['last_shield_milestone'] as num?)?.toInt() ?? 0,
      pausedUntil: json['paused_until'] as String?,
      healthMetric: json['health_metric'] as String?,
      sortOrder: (json['sort_order'] as num?)?.toInt() ?? 0,
      isArchived: (json['is_archived'] ?? false) as bool,
      createdAt: createdAt,
      updatedAt: json['updated_at'] != null
          ? DateTime.parse(json['updated_at'] as String).toUtc()
          : DateTime.now().toUtc(),
      deletedAt: json['deleted_at'] != null
          ? DateTime.parse(json['deleted_at'] as String).toUtc()
          : null,
      syncSeq: (json['sync_seq'] as num?)?.toInt() ?? 0,
      entries: entriesMap,
    );
  }

  Map<String, dynamic> toJson({bool includeEntries = true}) => {
        'id': id,
        'name': name,
        'description': description,
        'icon': icon,
        'color': colorHex,
        'tracking_type': _serializeTracking(trackingType),
        'habit_mode': isQuit ? 'quit' : 'build',
        'target_value': targetValue,
        'unit': unit,
        'frequency_type': _serializeFreq(frequencyType),
        'frequency_target': frequencyTarget,
        'frequency_days': frequencyDays,
        'category': category,
        'reminder_time': reminderTime,
        if (quitStartedAt != null)
          'quit_started_at': quitStartedAt!.toUtc().toIso8601String(),
        if (lastSlipAt != null)
          'last_slip_at': lastSlipAt!.toUtc().toIso8601String(),
        'streak_shields': streakShields,
        'last_shield_milestone': lastShieldMilestone,
        if (pausedUntil != null) 'paused_until': pausedUntil,
        if (healthMetric != null) 'health_metric': healthMetric,
        'sort_order': sortOrder,
        'is_archived': isArchived,
        'created_at': createdAt.toUtc().toIso8601String(),
        'updated_at': updatedAt.toUtc().toIso8601String(),
        'deleted_at': deletedAt?.toUtc().toIso8601String(),
        'sync_seq': syncSeq,
        if (includeEntries)
          'entries': entries.values.map((e) => e.toJson()).toList(),
      };
}

class UserProfile {
  final String id;
  final String email;
  final String name;
  final String themeMode;
  final int weekStartDay;

  const UserProfile({
    required this.id,
    required this.email,
    required this.name,
    this.themeMode = 'dark',
    this.weekStartDay = 1,
  });

  factory UserProfile.fromJson(Map<String, dynamic> json) => UserProfile(
        id: (json['id'] ?? '') as String,
        email: (json['email'] ?? '') as String,
        name: (json['name'] ?? 'Habit Builder') as String,
        themeMode: (json['theme_mode'] ?? 'dark') as String,
        weekStartDay: (json['week_start_day'] as num?)?.toInt() ?? 1,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'email': email,
        'name': name,
        'theme_mode': themeMode,
        'week_start_day': weekStartDay,
      };
}
