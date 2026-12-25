import 'package:flutter/material.dart';
import '../theme/habit_catalog.dart';

enum TrackingType { boolean, count, measurement }

enum HabitMode { build, quit }

enum FrequencyType { daily, weekly, specificDays }

enum DashboardLayout { classic, compact, weekly }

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
  final String? note;
  final DateTime updatedAt;

  const HabitEntry({
    required this.id,
    required this.habitId,
    required this.date,
    required this.value,
    this.note,
    required this.updatedAt,
  });

  HabitEntry copyWith({
    double? value,
    String? note,
    bool clearNote = false,
    DateTime? updatedAt,
  }) {
    return HabitEntry(
      id: id,
      habitId: habitId,
      date: date,
      value: value ?? this.value,
      note: clearNote ? null : (note ?? this.note),
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  factory HabitEntry.fromJson(Map<String, dynamic> json) {
    return HabitEntry(
      id: (json['id'] ?? '${json['habit_id']}_${json['date']}') as String,
      habitId: (json['habit_id'] ?? '') as String,
      date: (json['date'] ?? '') as String,
      value: (json['value'] as num?)?.toDouble() ?? 0.0,
      note: json['note'] as String?,
      updatedAt: json['updated_at'] != null
          ? DateTime.parse(json['updated_at'] as String).toUtc()
          : DateTime.now().toUtc(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'habit_id': habitId,
        'date': date,
        'value': value,
        'note': note,
        'updated_at': updatedAt.toUtc().toIso8601String(),
      };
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
  final int sortOrder;
  final bool isArchived;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;
  final Map<String, HabitEntry> entries;

  const Habit({
    required this.id,
    required this.name,
    this.description = '',
    this.icon = 'bolt',
    this.colorHex = '#FF6B4A',
    this.trackingType = TrackingType.boolean,
    this.habitMode = HabitMode.build,
    this.targetValue = 1.0,
    this.unit = '',
    this.frequencyType = FrequencyType.daily,
    this.frequencyTarget = 7,
    this.frequencyDays = const [1, 2, 3, 4, 5, 6, 7],
    this.category = 'General',
    this.reminderTime,
    this.sortOrder = 0,
    this.isArchived = false,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
    this.entries = const {},
  });

  Color get color => HabitCatalog.parseColor(colorHex);
  IconData get iconData => HabitCatalog.iconFor(icon);
  bool get hasEmojiIcon => icon.startsWith('emoji:') && icon.length > 6;
  String? get emojiGlyph => hasEmojiIcon ? icon.substring(6) : null;
  bool get isQuit => habitMode == HabitMode.quit;

  bool isScheduledOn(DateTime day) {
    if (isQuit || frequencyType != FrequencyType.specificDays) return true;
    return frequencyDays.contains(day.weekday);
  }

  /// Number of calendar days since the most recent completion (0 if done today).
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

  /// Consecutive missed scheduled days before today (ignoring rest days).
  int missedScheduledDays({DateTime? now}) {
    if (isQuit) return 0;
    final today = dateOnly(now ?? DateTime.now());
    final earliest = _earliestDate(today);
    if (isCompletedOn(today, now: today)) return 0;

    var missed = 0;
    var probe = today.subtract(const Duration(days: 1));
    while (!probe.isBefore(earliest)) {
      if (isCompletedOn(probe, now: today)) {
        break;
      }
      if (isScheduledOn(probe)) {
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
    int? sortOrder,
    bool? isArchived,
    DateTime? updatedAt,
    DateTime? deletedAt,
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
      sortOrder: sortOrder ?? this.sortOrder,
      isArchived: isArchived ?? this.isArchived,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
      entries: entries ?? this.entries,
    );
  }

  double valueForDate(DateTime day) {
    final entry = entries[formatDateKey(day)];
    return entry?.value ?? 0.0;
  }

  HabitEntry? entryForDate(DateTime day) => entries[formatDateKey(day)];

  /// Returns progress ratio 0.0 .. 1.0 for a calendar day.
  /// For quit habits: 1.0 means clean day, -1.0 means slip logged, 0.0 means before start/future.
  double progressForDate(DateTime day, {DateTime? now}) {
    final today = dateOnly(now ?? DateTime.now());
    final d = dateOnly(day);
    if (d.isAfter(today)) return 0.0;

    final entry = entries[formatDateKey(d)];
    if (isQuit) {
      final start = dateOnly(createdAt.toLocal());
      if (d.isBefore(start)) return 0.0;
      if (entry != null && entry.value >= 1.0) return -1.0; // Slip!
      return 1.0; // Clean day!
    }

    if (entry == null || entry.value <= 0) return 0.0;
    if (targetValue <= 0) return 1.0;
    return (entry.value / targetValue).clamp(0.0, 1.0);
  }

  bool isCompletedOn(DateTime day, {DateTime? now}) {
    return progressForDate(day, now: now) >= 1.0;
  }

  bool isSlippedOn(DateTime day, {DateTime? now}) {
    return isQuit && progressForDate(day, now: now) < 0.0;
  }

  int currentStreak({DateTime? now}) {
    final today = dateOnly(now ?? DateTime.now());
    final earliest = _earliestDate(today);

    if (isQuit) {
      if (!isCompletedOn(today, now: today)) return 0;
      var streak = 0;
      var probe = today;
      while (!probe.isBefore(earliest)) {
        if (isCompletedOn(probe, now: today)) {
          streak++;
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

      // Count completions in the current (in-progress) week without breaking on remaining days.
      var c = currentWeekStart.isBefore(earliest) ? earliest : currentWeekStart;
      while (!c.isAfter(today)) {
        if (isCompletedOn(c, now: today)) streak++;
        c = c.add(const Duration(days: 1));
      }

      // Walk backwards across prior full calendar weeks that met the weekly target.
      var weekStart = currentWeekStart.subtract(const Duration(days: 7));
      while (!weekStart.add(const Duration(days: 6)).isBefore(earliest)) {
        final weekEnd = weekStart.add(const Duration(days: 6));
        final effectiveStart = weekStart.isBefore(earliest) ? earliest : weekStart;
        var done = 0;
        var cursor = effectiveStart;
        while (!cursor.isAfter(weekEnd)) {
          if (isCompletedOn(cursor, now: today)) done++;
          cursor = cursor.add(const Duration(days: 1));
        }
        final daysAvailable = weekEnd.difference(effectiveStart).inDays + 1;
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

    if (frequencyType == FrequencyType.specificDays) {
      var streak = 0;
      var probe = today;
      if (!isCompletedOn(today, now: today)) {
        probe = today.subtract(const Duration(days: 1));
      }
      while (!probe.isBefore(earliest)) {
        if (isCompletedOn(probe, now: today)) {
          streak++;
        } else if (isScheduledOn(probe)) {
          break;
        }
        probe = probe.subtract(const Duration(days: 1));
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
        probe = probe.subtract(const Duration(days: 1));
      } else {
        break;
      }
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
        var cursor = effectiveStart;
        while (!cursor.isAfter(weekEnd)) {
          if (isCompletedOn(cursor, now: today)) done++;
          cursor = cursor.add(const Duration(days: 1));
        }
        final isCurrentWeek = weekStart == currentWeekStart;
        final daysAvailable = weekEnd.difference(effectiveStart).inDays + 1;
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
      } else if (!isQuit &&
          frequencyType == FrequencyType.specificDays &&
          !isScheduledOn(cursor)) {
        // Rest day does not break a specific-days streak.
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
    final totalDays = today.difference(start).inDays + 1;
    if (totalDays <= 0) return 0;

    var done = 0;
    var scheduledDays = 0;
    var cursor = start;
    while (!cursor.isAfter(today)) {
      if (isCompletedOn(cursor, now: today)) done++;
      if (isScheduledOn(cursor)) scheduledDays++;
      cursor = cursor.add(const Duration(days: 1));
    }

    if (!isQuit && frequencyType == FrequencyType.specificDays) {
      if (scheduledDays <= 0) return done > 0 ? 100.0 : 0.0;
      return ((done / scheduledDays) * 100.0).clamp(0.0, 100.0);
    }
    if (!isQuit && frequencyType == FrequencyType.weekly) {
      final expected = (totalDays / 7.0) * frequencyTarget.clamp(1, 7);
      if (expected <= 0) return 0.0;
      return ((done / expected) * 100.0).clamp(0.0, 100.0);
    }
    return ((done / totalDays) * 100.0).clamp(0.0, 100.0);
  }

  /// Completions per weekday index 1..7 (Mon..Sun).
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

  /// Last 8 weeks completions count (oldest -> newest).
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
    var earliest = dateOnly(createdAt.toLocal());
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
    if (isQuit) return 'Quit habit · Clean streak';
    if (trackingType == TrackingType.boolean) {
      if (frequencyType == FrequencyType.weekly) {
        return '$frequencyTarget× per week';
      }
      if (frequencyType == FrequencyType.specificDays) {
        return '${frequencyDays.length} days / week';
      }
      return 'Daily goal';
    }
    final formattedTarget = targetValue == targetValue.roundToDouble()
        ? targetValue.toInt().toString()
        : targetValue.toStringAsFixed(1);
    final u = unit.isEmpty ? '' : ' $unit';
    return '$formattedTarget$u / day';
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

  static String _serializeTracking(TrackingType t) {
    switch (t) {
      case TrackingType.count:
        return 'count';
      case TrackingType.measurement:
        return 'measurement';
      case TrackingType.boolean:
        return 'boolean';
    }
  }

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
    final entriesMap = <String, HabitEntry>{};
    final rawEntries = json['entries'];
    if (rawEntries is List) {
      for (final item in rawEntries) {
        if (item is Map<String, dynamic>) {
          final e = HabitEntry.fromJson(item);
          entriesMap[e.date] = e;
        }
      }
    } else if (rawEntries is Map<String, dynamic>) {
      rawEntries.forEach((k, v) {
        if (v is Map<String, dynamic>) {
          entriesMap[k] = HabitEntry.fromJson(v);
        }
      });
    }

    final rawDays = json['frequency_days'];
    List<int> days = const [1, 2, 3, 4, 5, 6, 7];
    if (rawDays is List) {
      days = rawDays.map((e) => (e as num).toInt()).toList();
    }

    return Habit(
      id: (json['id'] ?? '') as String,
      name: (json['name'] ?? 'Habit') as String,
      description: (json['description'] ?? '') as String,
      icon: (json['icon'] ?? 'bolt') as String,
      colorHex: (json['color'] ?? '#FF6B4A') as String,
      trackingType: _parseTracking(json['tracking_type'] as String?),
      habitMode: _parseMode(json['habit_mode'] as String?),
      targetValue: (json['target_value'] as num?)?.toDouble() ?? 1.0,
      unit: (json['unit'] ?? '') as String,
      frequencyType: _parseFreq(json['frequency_type'] as String?),
      frequencyTarget: (json['frequency_target'] as num?)?.toInt() ?? 7,
      frequencyDays: days.isEmpty ? const [1, 2, 3, 4, 5, 6, 7] : days,
      category: (json['category'] ?? 'General') as String,
      reminderTime: json['reminder_time'] as String?,
      sortOrder: (json['sort_order'] as num?)?.toInt() ?? 0,
      isArchived: (json['is_archived'] ?? false) as bool,
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'] as String).toUtc()
          : DateTime.now().toUtc(),
      updatedAt: json['updated_at'] != null
          ? DateTime.parse(json['updated_at'] as String).toUtc()
          : DateTime.now().toUtc(),
      deletedAt: json['deleted_at'] != null
          ? DateTime.parse(json['deleted_at'] as String).toUtc()
          : null,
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
        'sort_order': sortOrder,
        'is_archived': isArchived,
        'created_at': createdAt.toUtc().toIso8601String(),
        'updated_at': updatedAt.toUtc().toIso8601String(),
        'deleted_at': deletedAt?.toUtc().toIso8601String(),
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
