import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/todo_day_service.dart';

class Habit {
  final String id;
  String name;
  String subtitle;

  Habit({required this.id, required this.name, required this.subtitle});
}

class DayData {
  final DateTime date;
  final List<Habit> habits;
  final Set<String> checked;

  DayData({required this.date, required this.habits, required this.checked});

  int get doneCount => checked.length;
  int get totalCount => habits.length;
  bool get isPerfect => habits.isNotEmpty && checked.length == habits.length;
}

class AppState extends ChangeNotifier {
  final DateTime _today = DateTime.now();
  final TodoDayService _todoDayService = TodoDayService();
  static const Duration _syncDebounce = Duration(minutes: 5);
  Timer? _syncTimer;
  bool _syncInFlight = false;
  bool _syncPending = false;
  final Map<String, String> _lastSyncedStateByDay = {};

  int? _serverCurrentStreak;
  int? _serverMaxStreak;
  int? _serverPerfectDays;

  // Generate last 30 days + next 4 days for the scroll
  late final List<DateTime> _allDays;
  late int _selectedIndex;

  // Per-day habit lists and checked state
  final Map<String, DayData> _dayData = {};

  AppState() {
    final now = DateTime.now();
    _allDays = List.generate(34, (i) {
      final d = now.subtract(Duration(days: 29 - i));
      return DateTime(d.year, d.month, d.day);
    });
    _selectedIndex = 29; // today

    // Seed today and yesterday with default habits
    final defaultHabits = [
      Habit(id: 'h1', name: 'Wake up at 6am', subtitle: 'early riser'),
      Habit(id: 'h2', name: 'Leetcode', subtitle: 'one problem'),
      Habit(id: 'h3', name: 'Gym session', subtitle: '45 mins'),
      Habit(id: 'h4', name: 'Read 20 pages', subtitle: 'non-fiction'),
      Habit(id: 'h5', name: 'Meditation', subtitle: '10 mins'),
    ];
    for (final day in [_allDays[29], _allDays[28]]) {
      _dayData[_key(day)] = DayData(
        date: day,
        habits: List.from(defaultHabits.map((h) => Habit(id: h.id, name: h.name, subtitle: h.subtitle))),
        checked: {},
      );
    }
    // Mark yesterday partially done for realism
    _dayData[_key(_allDays[28])]!.checked.addAll({'h1', 'h2', 'h3'});

    // Seed an older (locked) day with a couple of sample tasks for UI preview
    final lockedIndex = 25; // a few days before today (locked/view-only)
    if (lockedIndex >= 0 && lockedIndex < _allDays.length) {
      final lockedDay = _allDays[lockedIndex];
      final k = _key(lockedDay);
      _dayData[k] = DayData(
        date: lockedDay,
        habits: [
          Habit(id: 'lh1', name: 'Evening walk', subtitle: '30 mins'),
          Habit(id: 'lh2', name: 'Write journal', subtitle: '5 mins'),
        ],
        checked: {},
      );
    }

    // Try load saved data (non-blocking)
    _loadFromPrefs();
  }

  Future<void> _loadFromPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final s = prefs.getString('todo.data');
      final idx = prefs.getInt('todo.selectedIndex');
      if (idx != null && idx >= 0 && idx < _allDays.length) {
        _selectedIndex = idx;
      }
      if (s == null) return;
      final Map<String, dynamic> map = jsonDecode(s);
      _dayData.clear();
      map.forEach((k, v) {
        try {
          final dateParts = k.split('-');
          final d = DateTime(int.parse(dateParts[0]), int.parse(dateParts[1]), int.parse(dateParts[2]));
          final List habitsJson = v['habits'] ?? [];
          final List checkedJson = List<String>.from(v['checked'] ?? []);
          final habits = habitsJson.map((h) => Habit(id: h['id'], name: h['name'], subtitle: h['subtitle'])).toList();
          _dayData[k] = DayData(date: d, habits: List.from(habits), checked: Set.from(checkedJson));
        } catch (_) {
          // ignore malformed entries
        }
      });
      notifyListeners();
    } catch (e) {
      // ignore load errors
    }
  }

  Future<void> _saveToPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final Map<String, dynamic> out = {};
      _dayData.forEach((k, v) {
        out[k] = {
          'habits': v.habits.map((h) => {'id': h.id, 'name': h.name, 'subtitle': h.subtitle}).toList(),
          'checked': v.checked.toList(),
        };
      });
      await prefs.setString('todo.data', jsonEncode(out));
      await prefs.setInt('todo.selectedIndex', _selectedIndex);
    } catch (_) {}
  }

  String _key(DateTime d) => '${d.year}-${d.month}-${d.day}';

  DateTime get today => _today;
  List<DateTime> get allDays => _allDays;
  int get selectedIndex => _selectedIndex;
  DateTime get selectedDay => _allDays[_selectedIndex];

  DayData get selectedDayData {
    final key = _key(selectedDay);
    if (!_dayData.containsKey(key)) {
      _dayData[key] = DayData(date: selectedDay, habits: [], checked: {});
    }
    return _dayData[key]!;
  }

  bool isEditable(DateTime day) {
    final todayKey = _key(_today);
    final k = _key(day);
    return k == todayKey;
  }

  bool isToday(DateTime d) => _key(d) == _key(_today);
  bool isFuture(DateTime d) => d.isAfter(_today);

  void selectDay(int index) {
    _selectedIndex = index;
    notifyListeners();
    _saveToPrefs();
    unawaited(loadDayFromApi(selectedDay));
  }

  Future<void> loadDayFromApi(DateTime day) async {
    try {
      final response = await _todoDayService.fetchTodoDay(day);
      final key = _key(day);
      final habits = <Habit>[];
      final checked = <String>{};

      for (var i = 0; i < response.todo.length; i++) {
        habits.add(Habit(
          id: 'todo_$i',
          name: response.todo[i],
          subtitle: 'to do',
        ));
      }

      for (var i = 0; i < response.did.length; i++) {
        final habitId = 'did_$i';
        habits.add(Habit(
          id: habitId,
          name: response.did[i],
          subtitle: 'done',
        ));
        checked.add(habitId);
      }

      _dayData[key] = DayData(
        date: response.date,
        habits: habits,
        checked: checked,
      );
      _lastSyncedStateByDay[key] = _dayStateSignature(day);
      notifyListeners();
      _saveToPrefs();
    } catch (e) {
      // Keep the seeded/local day data when the network request fails.
      debugPrint('Failed to load todo day for $day: $e');
    }
  }

  void toggleHabit(String habitId) {
    final data = selectedDayData;
    if (data.checked.contains(habitId)) {
      data.checked.remove(habitId);
    } else {
      data.checked.add(habitId);
    }
    notifyListeners();
    _saveToPrefs();
    _scheduleSyncSelectedDay();
  }

  void addHabit(String name, String subtitle) {
    final data = selectedDayData;
    final id = 'custom_${DateTime.now().millisecondsSinceEpoch}';
    data.habits.add(Habit(id: id, name: name, subtitle: subtitle));
    notifyListeners();
    _saveToPrefs();
    _scheduleSyncSelectedDay();
  }

  void updateHabit(String habitId, String name, String subtitle) {
    final data = selectedDayData;
    for (final habit in data.habits) {
      if (habit.id == habitId) {
        if (habit.name == name && habit.subtitle == subtitle) {
          return;
        }
        habit.name = name;
        habit.subtitle = subtitle;
        notifyListeners();
        _saveToPrefs();
        _scheduleSyncSelectedDay();
        return;
      }
    }
  }

  String _dayStateSignature(DateTime day) {
    final key = _key(day);
    final data = _dayData[key];
    if (data == null) return '{"todo":[],"did":[]}';

    final todo = <String>[];
    final did = <String>[];
    for (final habit in data.habits) {
      if (data.checked.contains(habit.id)) {
        did.add(habit.name);
      } else {
        todo.add(habit.name);
      }
    }

    return jsonEncode({'todo': todo, 'did': did});
  }

  void removeHabit(String habitId) {
    final data = selectedDayData;
    data.habits.removeWhere((h) => h.id == habitId);
    data.checked.remove(habitId);
    notifyListeners();
    _saveToPrefs();
    _scheduleSyncSelectedDay();
  }

  /// Insert a habit at a given index for the selected day (public helper).
  void insertHabitAt(Habit habit, int index) {
    final data = selectedDayData;
    if (index < 0 || index > data.habits.length) index = data.habits.length;
    data.habits.insert(index, habit);
    notifyListeners();
    _saveToPrefs();
    _scheduleSyncSelectedDay();
  }

  // Streak = consecutive days where at least 1 task was done up to today
  int get currentStreak {
    if (_serverCurrentStreak != null) return _serverCurrentStreak!;
    int streak = 0;
    for (int i = 29; i >= 0; i--) {
      final data = _dayData[_key(_allDays[i])];
      if (data != null && data.doneCount > 0) {
        streak++;
      } else {
        break;
      }
    }
    return streak;
  }

  int get bestStreak {
    if (_serverMaxStreak != null) return _serverMaxStreak!;
    int best = 0, cur = 0;
    for (int i = 0; i <= 29; i++) {
      final data = _dayData[_key(_allDays[i])];
      if (data != null && data.doneCount > 0) {
        cur++;
        if (cur > best) best = cur;
      } else {
        cur = 0;
      }
    }
    return best;
  }

  int get perfectDays {
    if (_serverPerfectDays != null) return _serverPerfectDays!;
    return _dayData.values.where((d) => d.isPerfect).length;
  }

  Future<void> _syncSelectedDayToServer() async {
    _syncTimer?.cancel();
    _syncTimer = null;
    if (_syncInFlight) {
      _syncPending = true;
      return;
    }
    _syncInFlight = true;

    final data = selectedDayData;
    final todo = <String>[];
    final did = <String>[];

    for (final habit in data.habits) {
      if (data.checked.contains(habit.id)) {
        did.add(habit.name);
      } else {
        todo.add(habit.name);
      }
    }

    final dayKey = _key(selectedDay);
    final signature = jsonEncode({'todo': todo, 'did': did});
    final lastSynced = _lastSyncedStateByDay[dayKey];
    if (lastSynced == signature) {
      _syncInFlight = false;
      return;
    }

    try {
      final response = await _todoDayService.updateTodoState(
        date: selectedDay,
        todo: todo,
        did: did,
      );
      _lastSyncedStateByDay[dayKey] = signature;
      _serverCurrentStreak = response.currentStreak;
      _serverMaxStreak = response.maxStreak;
      _serverPerfectDays = response.perfectDays;
      notifyListeners();
    } catch (e) {
      debugPrint('Failed to sync todo state for ${selectedDay.toIso8601String()}: $e');
    } finally {
      _syncInFlight = false;
      if (_syncPending) {
        _syncPending = false;
        _scheduleSyncSelectedDay();
      }
    }
  }

  void _scheduleSyncSelectedDay({Duration delay = _syncDebounce}) {
    _syncTimer?.cancel();
    _syncTimer = Timer(delay, () {
      unawaited(_syncSelectedDayToServer());
    });
  }
}
