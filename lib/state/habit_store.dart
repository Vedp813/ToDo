import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../config.dart';
import '../models/habit.dart';
import '../services/api_client.dart';
import '../services/home_widget_service.dart';
import '../services/import_service.dart';
import '../services/notification_service.dart';
import '../theme/app_theme.dart';
import '../theme/habit_catalog.dart';

enum SyncStatus { offline, syncing, synced, error }

class HabitStore extends ChangeNotifier {
  static const _kHabitsKey = 'habitgrid.habits.v1';
  static const _kThemeKey = 'habitgrid.theme.v1';
  static const _kLayoutKey = 'habitgrid.layout.v1';
  static const _kWeekStartKey = 'habitgrid.week_start.v1';
  static const _kAccessTokenKey = 'habitgrid.access_token.v1';
  static const _kRefreshTokenKey = 'habitgrid.refresh_token.v1';
  static const _kUserKey = 'habitgrid.user.v1';
  static const _kLastSyncKey = 'habitgrid.last_sync.v1';
  static const _kSyncCursorKey = 'todone.sync_cursor.v2';
  static const _kDirtyPayloadSinceKey = 'todone.dirty_since.v2';
  static const _kOnboardedKey = 'discipline.onboarded.v1';
  static const _kDismissedBackupBannerKey = 'todone.dismissed_backup_banner.v1';
  static const _kPureBlackOledKey = 'todone.pure_black_oled.v1';
  static const _kThemePresetKey = 'todone.theme_preset.v1';
  static const _kSmartDigestEnabledKey = 'todone.smart_digest_enabled.v1';
  static const _kSmartDigestTimeKey = 'todone.smart_digest_time.v1';
  static const _kGlobalPausedUntilKey = 'todone.global_paused_until.v2';
  static const _kAnalyticsOptInKey = 'todone.analytics_opt_in.v2';

  final List<Habit> _habits = [];
  ThemeMode _themeMode = ThemeMode.dark;
  TodoThemePreset _themePreset = TodoThemePreset.midnightEmber;
  bool _pureBlackOled = false;
  DashboardLayout _layout = DashboardLayout.classic;
  int _weekStartDay = 1; // 1 = Mon, 7 = Sun
  String _selectedCategory = 'All';
  bool _hasCompletedOnboarding = false;
  bool _dismissedBackupBanner = false;
  bool _smartDigestEnabled = true;
  String _smartDigestTime = '20:00';
  String? _globalPausedUntil; // YYYY-MM-DD
  bool _analyticsOptIn = false;
  int _celebrationCounter = 0;

  late final ApiClient _api;
  String? _accessToken;
  String? _refreshToken;
  UserProfile? _user;
  DateTime? _lastSyncedAt;
  String? _syncCursor;
  DateTime? _dirtySince;
  SyncStatus _syncStatus = SyncStatus.offline;
  String? _syncError;
  bool _initialized = false;
  Timer? _syncDebounce;
  Timer? _jitteredBgTimer;

  HabitStore() {
    _api = ApiClient(baseUrl: defaultApiBaseUrl);
    NotificationService.instance.onForegroundMarkDone = (habitId) async {
      await quickAction(habitId);
    };
    unawaited(_init());
  }

  @override
  void dispose() {
    _syncDebounce?.cancel();
    _jitteredBgTimer?.cancel();
    if (NotificationService.instance.onForegroundMarkDone != null) {
      NotificationService.instance.onForegroundMarkDone = null;
    }
    super.dispose();
  }

  bool get isInitialized => _initialized;
  bool get hasCompletedOnboarding => _hasCompletedOnboarding;
  bool get dismissedBackupBanner => _dismissedBackupBanner;
  bool get pureBlackOled => _pureBlackOled;
  TodoThemePreset get themePreset => _themePreset;
  bool get smartDigestEnabled => _smartDigestEnabled;
  String get smartDigestTime => _smartDigestTime;
  String? get globalPausedUntil => _globalPausedUntil;
  bool get analyticsOptIn => _analyticsOptIn;
  int get celebrationCounter => _celebrationCounter;
  ThemeMode get themeMode => _themeMode;
  DashboardLayout get layout => _layout;
  int get weekStartDay => _weekStartDay;
  String get selectedCategory => _selectedCategory;
  UserProfile? get user => _user;
  bool get isSignedIn => _accessToken != null && _user != null;
  DateTime? get lastSyncedAt => _lastSyncedAt;
  String? get syncCursor => _syncCursor;
  SyncStatus get syncStatus => _syncStatus;
  String? get syncError => _syncError;

  bool get isGlobalRestModeActive {
    if (_globalPausedUntil == null || _globalPausedUntil!.length != 10) {
      return false;
    }
    try {
      final until = parseDateKey(_globalPausedUntil!);
      return !dateOnly(DateTime.now()).isAfter(until);
    } catch (_) {
      return false;
    }
  }

  /// Total earned Streak Shields currently stored across active habits (capped 0..3 per habit).
  int get totalAvailableShields {
    var sum = 0;
    for (final h in allActiveHabits) {
      sum += h.streakShields;
    }
    return sum;
  }

  List<Habit> get activeHabits {
    final list = _habits
        .where((h) => !h.isArchived && h.deletedAt == null)
        .toList()
      ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    if (_selectedCategory == 'All') return list;
    if (_selectedCategory == 'Quit') {
      return list.where((h) => h.isQuit || h.category == 'Quit').toList();
    }
    return list.where((h) => h.category == _selectedCategory).toList();
  }

  List<Habit> get allActiveHabits => _habits
      .where((h) => !h.isArchived && h.deletedAt == null)
      .toList()
    ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));

  List<Habit> get archivedHabits => _habits
      .where((h) => h.isArchived && h.deletedAt == null)
      .toList()
    ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));

  int get todayCompletedCount {
    final today = DateTime.now();
    return allActiveHabits.where((h) => h.isCompletedOn(today)).length;
  }

  double get todayCompletionRate {
    final total = allActiveHabits.length;
    if (total == 0) return 0;
    return todayCompletedCount / total;
  }

  bool get isTodayPerfect {
    final total = allActiveHabits.length;
    return total > 0 && todayCompletedCount == total;
  }

  int get overallBestStreak {
    var best = 0;
    for (final h in allActiveHabits) {
      final s = h.bestStreak();
      if (s > best) best = s;
    }
    return best;
  }

  int get overallCurrentStreak {
    var best = 0;
    for (final h in allActiveHabits) {
      final s = h.currentStreak();
      if (s > best) best = s;
    }
    return best;
  }

  List<({DateTime date, int done, int total})> get last7DaysRhythm {
    final today = dateOnly(DateTime.now());
    final active = allActiveHabits;
    final total = active.length;
    return List.generate(7, (i) {
      final d = today.subtract(Duration(days: 6 - i));
      final done = active.where((h) => h.isCompletedOn(d, now: today)).length;
      return (date: d, done: done, total: total);
    });
  }

  int get totalCompletionsAllHabits {
    var total = 0;
    for (final h in allActiveHabits) {
      total += h.totalCompletions();
    }
    return total;
  }

  Habit? byId(String id) {
    for (final h in _habits) {
      if (h.id == id && h.deletedAt == null) return h;
    }
    return null;
  }

  String _generateId() {
    final rng = Random.secure();
    final ts = DateTime.now().microsecondsSinceEpoch.toRadixString(36);
    final rand =
        List.generate(8, (_) => rng.nextInt(36).toRadixString(36)).join();
    return 'h_${ts}_$rand';
  }

  Future<void> _init() async {
    try {
      final prefs = await SharedPreferences.getInstance();

      _themeMode = _parseThemeMode(prefs.getString(_kThemeKey) ?? 'dark');
      _pureBlackOled = prefs.getBool(_kPureBlackOledKey) ?? false;
      final savedPreset = prefs.getString(_kThemePresetKey);
      if (savedPreset != null) {
        _themePreset = TodoThemePreset.fromId(savedPreset);
      } else if (_themeMode == ThemeMode.light) {
        _themePreset = TodoThemePreset.sacredParchment;
      } else if (_pureBlackOled) {
        _themePreset = TodoThemePreset.pureOled;
      } else {
        _themePreset = TodoThemePreset.midnightEmber;
      }
      _layout = _parseLayout(prefs.getString(_kLayoutKey) ?? 'classic');
      _weekStartDay = prefs.getInt(_kWeekStartKey) ?? 1;
      _dismissedBackupBanner = prefs.getBool(_kDismissedBackupBannerKey) ?? false;
      _smartDigestEnabled = prefs.getBool(_kSmartDigestEnabledKey) ?? true;
      _smartDigestTime = prefs.getString(_kSmartDigestTimeKey) ?? '20:00';
      _globalPausedUntil = prefs.getString(_kGlobalPausedUntilKey);
      _analyticsOptIn = prefs.getBool(_kAnalyticsOptInKey) ?? false;

      _accessToken = prefs.getString(_kAccessTokenKey);
      _refreshToken = prefs.getString(_kRefreshTokenKey);
      final userJson = prefs.getString(_kUserKey);
      if (userJson != null) {
        _user =
            UserProfile.fromJson(jsonDecode(userJson) as Map<String, dynamic>);
      }
      final lastSyncStr = prefs.getString(_kLastSyncKey);
      if (lastSyncStr != null) {
        _lastSyncedAt = DateTime.tryParse(lastSyncStr);
      }
      _syncCursor = prefs.getString(_kSyncCursorKey);
      final dirtyStr = prefs.getString(_kDirtyPayloadSinceKey);
      if (dirtyStr != null) {
        _dirtySince = DateTime.tryParse(dirtyStr);
      }

      final habitsJson = prefs.getString(_kHabitsKey);
      if (habitsJson != null) {
        final decoded = jsonDecode(habitsJson) as List;
        _habits
          ..clear()
          ..addAll(
            decoded.whereType<Map<String, dynamic>>().map(Habit.fromJson),
          );
      }

      final explicitlyOnboarded = prefs.getBool(_kOnboardedKey) ?? false;
      final hasUserHabits = _habits.any(
        (h) => h.deletedAt == null && !h.id.startsWith('demo_'),
      );
      _hasCompletedOnboarding =
          explicitlyOnboarded || hasUserHabits || isSignedIn;

      if (!_hasCompletedOnboarding && _habits.isNotEmpty) {
        _habits.clear();
        await _persistHabits();
      } else {
        await _reconcileStreakShields();
      }

      _syncNotifications();
      unawaited(
        HomeWidgetService.instance.syncWidgets(_habits, weekStartDay: _weekStartDay),
      );
      unawaited(syncFromHomeWidget());

      if (isSignedIn) {
        _syncStatus = SyncStatus.synced;
        scheduleJitteredBackgroundSync();
      }
    } catch (e) {
      debugPrint('HabitStore init error: $e');
    } finally {
      _initialized = true;
      notifyListeners();
    }
  }

  /// Compassionate Streak Engine:
  /// 1. Every 7 consecutive days of consistency awards +1 Streak Shield (up to 3 stored).
  /// 2. If yesterday was a single missed scheduled day on an active streak (>=2 days prior)
  ///    and the habit has >=1 stored shield, automatically deploys a frosted Streak Shield!
  Future<void> _reconcileStreakShields({DateTime? now}) async {
    final today = dateOnly(now ?? DateTime.now());
    final yesterday = today.subtract(const Duration(days: 1));
    final yKey = formatDateKey(yesterday);
    var mutated = false;

    for (var i = 0; i < _habits.length; i++) {
      var h = _habits[i];
      if (h.isArchived || h.deletedAt != null || h.isQuit) continue;

      // Auto-deploy 1 stored shield if yesterday was missed right after an active streak
      if (h.streakShields > 0 &&
          h.isScheduledOn(yesterday) &&
          !h.isPausedOn(yesterday) &&
          !h.isCompletedOn(yesterday, now: today) &&
          !h.isShieldedOn(yesterday)) {
        final twoDaysAgo = today.subtract(const Duration(days: 2));
        if (!twoDaysAgo.isBefore(dateOnly(h.createdAt.toLocal())) &&
            h.isCompletedOn(twoDaysAgo, now: today)) {
          final nowUtc = DateTime.now().toUtc();
          final updatedEntries = Map<String, HabitEntry>.from(h.entries);
          updatedEntries[yKey] = HabitEntry(
            id: '${h.id}_$yKey',
            habitId: h.id,
            date: yKey,
            value: 0.0,
            entryKind: EntryKind.shield,
            note: 'Streak Shield auto-protected missed day',
            updatedAt: nowUtc,
          );
          h = h.copyWith(
            streakShields: (h.streakShields - 1).clamp(0, 3),
            entries: updatedEntries,
            updatedAt: nowUtc,
          );
          _habits[i] = h;
          mutated = true;
        }
      }

      // Award +1 Streak Shield for each new 7-day streak milestone reached
      final streak = h.currentStreak(now: today);
      final milestone = (streak ~/ 7) * 7;
      if (milestone >= 7 && milestone > h.lastShieldMilestone) {
        final newlyEarned = ((milestone - h.lastShieldMilestone) ~/ 7).clamp(1, 3);
        final nextShields = (h.streakShields + newlyEarned).clamp(0, 3);
        _habits[i] = h.copyWith(
          streakShields: nextShields,
          lastShieldMilestone: milestone,
          updatedAt: DateTime.now().toUtc(),
        );
        mutated = true;
      }
    }

    if (mutated) {
      await _persistHabits();
      _markDirtyAndScheduleSync();
    }
  }

  /// Toggle Intentional Rest / Sick / Travel Mode globally (1–14 days, or `days == 0` to resume).
  Future<void> setGlobalRestMode({required int days}) async {
    final nowUtc = DateTime.now().toUtc();
    if (days <= 0) {
      _globalPausedUntil = null;
      for (var i = 0; i < _habits.length; i++) {
        if (_habits[i].deletedAt == null && _habits[i].pausedUntil != null) {
          _habits[i] = _habits[i].copyWith(
            clearPausedUntil: true,
            updatedAt: nowUtc,
          );
        }
      }
    } else {
      final clamped = days.clamp(1, 14);
      final untilDate =
          dateOnly(DateTime.now()).add(Duration(days: clamped - 1));
      final untilKey = formatDateKey(untilDate);
      _globalPausedUntil = untilKey;
      for (var i = 0; i < _habits.length; i++) {
        if (!_habits[i].isArchived && _habits[i].deletedAt == null) {
          _habits[i] = _habits[i].copyWith(
            pausedUntil: untilKey,
            updatedAt: nowUtc,
          );
        }
      }
    }

    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    if (_globalPausedUntil == null) {
      await prefs.remove(_kGlobalPausedUntilKey);
    } else {
      await prefs.setString(_kGlobalPausedUntilKey, _globalPausedUntil!);
    }
    await _persistHabits();
    _syncNotifications();
    _markDirtyAndScheduleSync();
  }

  /// Toggle per-habit Rest / Pause Mode (`days == 0` resumes immediately).
  Future<void> setHabitRestMode(String habitId, {required int days}) async {
    final idx = _habits.indexWhere((h) => h.id == habitId);
    if (idx == -1) return;
    final nowUtc = DateTime.now().toUtc();
    if (days <= 0) {
      _habits[idx] = _habits[idx].copyWith(
        clearPausedUntil: true,
        updatedAt: nowUtc,
      );
    } else {
      final untilDate =
          dateOnly(DateTime.now()).add(Duration(days: days.clamp(1, 14) - 1));
      _habits[idx] = _habits[idx].copyWith(
        pausedUntil: formatDateKey(untilDate),
        updatedAt: nowUtc,
      );
    }
    notifyListeners();
    await _persistHabits();
    _syncNotifications();
    _markDirtyAndScheduleSync();
  }

  Future<void> setAnalyticsOptIn(bool enabled) async {
    if (_analyticsOptIn == enabled) return;
    _analyticsOptIn = enabled;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kAnalyticsOptInKey, enabled);
  }

  Future<void> completeOnboarding(List<StarterHabitTemplate> selected) async {
    final now = DateTime.now().toUtc();
    for (var i = 0; i < selected.length; i++) {
      final tpl = selected[i];
      _habits.add(
        Habit(
          id: _generateId(),
          name: tpl.name,
          description: tpl.description,
          icon: tpl.icon,
          colorHex: tpl.colorHex,
          trackingType: tpl.trackingType,
          habitMode: tpl.habitMode,
          targetValue: tpl.targetValue,
          unit: tpl.unit,
          category: tpl.category,
          reminderTime: tpl.defaultReminder,
          quitStartedAt: tpl.habitMode == HabitMode.quit ? now : null,
          sortOrder: i,
          createdAt: now,
          updatedAt: now,
        ),
      );
    }
    _hasCompletedOnboarding = true;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kOnboardedKey, true);
    await _persistHabits();
    _syncNotifications();
    _markDirtyAndScheduleSync();
  }

  void _syncNotifications() {
    unawaited(
      NotificationService.instance.syncHabitReminders(
        _habits,
        smartDigestEnabled: _smartDigestEnabled,
        smartDigestTime: _smartDigestTime,
        globalRestActive: isGlobalRestModeActive,
      ),
    );
  }

  void refreshReminders() => _syncNotifications();

  Future<void> markOnboardingComplete() async {
    _hasCompletedOnboarding = true;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kOnboardedKey, true);
  }

  /// Merges any check-ins performed directly from Android or iOS Home Screen Widgets.
  Future<void> syncFromHomeWidget() async {
    try {
      final wasPerfectToday = isTodayPerfect;
      final beforeSnapshot =
          jsonEncode(_habits.map((h) => h.toJson()).toList());

      final prefs = await SharedPreferences.getInstance();
      await prefs.reload();
      final habitsJson = prefs.getString(_kHabitsKey);
      var androidChanged = false;
      if (habitsJson != null) {
        final decoded = (jsonDecode(habitsJson) as List)
            .whereType<Map<String, dynamic>>()
            .map(Habit.fromJson)
            .toList();
        if (decoded.isNotEmpty) {
          final afterSnapshot =
              jsonEncode(decoded.map((h) => h.toJson()).toList());
          androidChanged = afterSnapshot != beforeSnapshot;
          _habits
            ..clear()
            ..addAll(decoded);
        }
      }

      final pending =
          await HomeWidgetService.instance.drainPendingIOSCheckins();
      var iosChanged = false;
      for (final item in pending) {
        final hid = item['habitId'];
        final dateStr = item['date'];
        if (hid == null || hid.isEmpty) continue;
        final d = (dateStr != null && dateStr.length == 10)
            ? parseDateKey(dateStr)
            : dateOnly(DateTime.now());
        await quickAction(hid, date: d);
        iosChanged = true;
      }

      if (androidChanged && !iosChanged) {
        await _reconcileStreakShields();
        if (!wasPerfectToday && isTodayPerfect) {
          _celebrationCounter++;
          _playCelebratoryHapticPulse();
        }
        notifyListeners();
        _syncNotifications();
        _markDirtyAndScheduleSync();
      } else if (!iosChanged) {
        notifyListeners();
      }

      if (!iosChanged) {
        unawaited(
          HomeWidgetService.instance
              .syncWidgets(_habits, weekStartDay: _weekStartDay),
        );
      }
    } catch (e) {
      debugPrint('syncFromHomeWidget error: $e');
    }
  }

  void _playCelebratoryHapticPulse() {
    HapticFeedback.mediumImpact();
    Future<void>.delayed(const Duration(milliseconds: 110), () {
      HapticFeedback.heavyImpact();
    });
  }

  Future<void> _persistHabits() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final encoded = jsonEncode(_habits.map((h) => h.toJson()).toList());
      await prefs.setString(_kHabitsKey, encoded);
      unawaited(
        HomeWidgetService.instance
            .syncWidgets(_habits, weekStartDay: _weekStartDay),
      );
    } catch (e) {
      debugPrint('Persist habits error: $e');
    }
  }

  // ── UI Preferences ────────────────────────────────────────────────────────

  void setCategory(String category) {
    if (_selectedCategory == category) return;
    _selectedCategory = category;
    notifyListeners();
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    _themeMode = mode;
    if (mode == ThemeMode.light) {
      _themePreset = TodoThemePreset.sacredParchment;
      _pureBlackOled = false;
    } else if (mode == ThemeMode.dark && _themePreset.isLight) {
      _themePreset =
          _pureBlackOled ? TodoThemePreset.pureOled : TodoThemePreset.midnightEmber;
    }
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kThemeKey, _serializeThemeMode(mode));
    await prefs.setString(_kThemePresetKey, _themePreset.id);
    await prefs.setBool(_kPureBlackOledKey, _pureBlackOled);
  }

  Future<void> setThemePreset(TodoThemePreset preset) async {
    _themePreset = preset;
    _pureBlackOled = preset == TodoThemePreset.pureOled;
    _themeMode = preset.isLight ? ThemeMode.light : ThemeMode.dark;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kThemePresetKey, preset.id);
    await prefs.setString(_kThemeKey, _serializeThemeMode(_themeMode));
    await prefs.setBool(_kPureBlackOledKey, _pureBlackOled);
  }

  Future<void> setPureBlackOled(bool enabled) async {
    if (_pureBlackOled == enabled) return;
    _pureBlackOled = enabled;
    if (enabled) {
      _themePreset = TodoThemePreset.pureOled;
      _themeMode = ThemeMode.dark;
    } else if (_themePreset == TodoThemePreset.pureOled) {
      _themePreset = TodoThemePreset.midnightEmber;
    }
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kPureBlackOledKey, enabled);
    await prefs.setString(_kThemePresetKey, _themePreset.id);
    await prefs.setString(_kThemeKey, _serializeThemeMode(_themeMode));
  }

  Future<void> dismissBackupBanner() async {
    if (_dismissedBackupBanner) return;
    _dismissedBackupBanner = true;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kDismissedBackupBannerKey, true);
  }

  Future<void> setSmartDigestEnabled(bool enabled) async {
    if (_smartDigestEnabled == enabled) return;
    _smartDigestEnabled = enabled;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kSmartDigestEnabledKey, enabled);
    _syncNotifications();
  }

  Future<void> setSmartDigestTime(String hhmm) async {
    _smartDigestTime = hhmm;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kSmartDigestTimeKey, hhmm);
    _syncNotifications();
  }

  Future<void> setLayout(DashboardLayout layout) async {
    _layout = layout;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kLayoutKey, layout.name);
  }

  Future<void> setWeekStartDay(int day) async {
    _weekStartDay = day == 7 ? 7 : 1;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_kWeekStartKey, _weekStartDay);
    unawaited(
      HomeWidgetService.instance
          .syncWidgets(_habits, weekStartDay: _weekStartDay),
    );
  }

  // ── Habit CRUD & Check-ins ────────────────────────────────────────────────

  static String _clampLen(String s, int max) =>
      s.length <= max ? s : s.substring(0, max);

  Future<Habit> createHabit({
    required String name,
    String description = '',
    String icon = 'bolt',
    String colorHex = '#8B5CF6',
    TrackingType trackingType = TrackingType.boolean,
    HabitMode habitMode = HabitMode.build,
    double targetValue = 1.0,
    String unit = '',
    FrequencyType frequencyType = FrequencyType.daily,
    int frequencyTarget = 7,
    List<int> frequencyDays = const [1, 2, 3, 4, 5, 6, 7],
    String category = 'General',
    String? reminderTime,
    String? healthMetric,
  }) async {
    final now = DateTime.now().toUtc();
    final habit = Habit(
      id: _generateId(),
      name: _clampLen(name.trim(), 120),
      description: _clampLen(description.trim(), 280),
      icon: icon,
      colorHex: colorHex,
      trackingType: trackingType,
      habitMode: habitMode,
      targetValue: targetValue <= 0 ? 1.0 : targetValue,
      unit: _clampLen(unit.trim(), 32),
      frequencyType: frequencyType,
      frequencyTarget: frequencyTarget,
      frequencyDays: frequencyDays,
      category: _clampLen(category.trim(), 48),
      reminderTime: reminderTime,
      quitStartedAt: habitMode == HabitMode.quit ? now : null,
      healthMetric: healthMetric,
      sortOrder: allActiveHabits.length,
      createdAt: now,
      updatedAt: now,
    );
    _habits.add(habit);
    notifyListeners();
    await _persistHabits();
    _syncNotifications();
    _markDirtyAndScheduleSync();
    return habit;
  }

  Future<void> updateHabit(Habit updated) async {
    final idx = _habits.indexWhere((h) => h.id == updated.id);
    if (idx == -1) return;
    _habits[idx] = updated.copyWith(updatedAt: DateTime.now().toUtc());
    notifyListeners();
    await _persistHabits();
    _syncNotifications();
    _markDirtyAndScheduleSync();
  }

  Future<void> toggleArchive(String habitId) async {
    final idx = _habits.indexWhere((h) => h.id == habitId);
    if (idx == -1) return;
    final current = _habits[idx];
    _habits[idx] = current.copyWith(
      isArchived: !current.isArchived,
      updatedAt: DateTime.now().toUtc(),
    );
    notifyListeners();
    await _persistHabits();
    _syncNotifications();
    _markDirtyAndScheduleSync();
  }

  Future<void> deleteHabit(String habitId) async {
    final idx = _habits.indexWhere((h) => h.id == habitId);
    if (idx == -1) return;
    final now = DateTime.now().toUtc();
    _habits[idx] = _habits[idx].copyWith(deletedAt: now, updatedAt: now);
    notifyListeners();
    await _persistHabits();
    _syncNotifications();
    _markDirtyAndScheduleSync();
  }

  Future<void> reorderActiveHabits(int oldIndex, int newIndex) async {
    final active = allActiveHabits;
    if (oldIndex < 0 || oldIndex >= active.length) return;
    if (newIndex > oldIndex) newIndex--;
    if (newIndex < 0 || newIndex >= active.length) return;

    final moved = active.removeAt(oldIndex);
    active.insert(newIndex, moved);
    final now = DateTime.now().toUtc();
    for (var i = 0; i < active.length; i++) {
      final idx = _habits.indexWhere((h) => h.id == active[i].id);
      if (idx != -1) {
        _habits[idx] = _habits[idx].copyWith(sortOrder: i, updatedAt: now);
      }
    }
    notifyListeners();
    await _persistHabits();
    _markDirtyAndScheduleSync();
  }

  Future<void> quickAction(String habitId, {DateTime? date}) async {
    final idx = _habits.indexWhere((h) => h.id == habitId);
    if (idx == -1) return;
    final habit = _habits[idx];
    final targetDate = dateOnly(date ?? DateTime.now());
    final currentVal = habit.valueForDate(targetDate);

    if (habit.isQuit) {
      // Toggle explicit Verified Clean Day (never logs an accidental slip!)
      final alreadyVerified = habit.isVerifiedCleanOn(targetDate);
      if (alreadyVerified && targetDate == dateOnly(DateTime.now())) {
        await clearEntry(habitId: habitId, date: targetDate);
      } else {
        await setEntry(
          habitId: habitId,
          date: targetDate,
          value: 0.0,
          entryKind: EntryKind.progress,
          keepExistingNote: true,
        );
      }
      return;
    }

    if (habit.trackingType == TrackingType.boolean) {
      await setEntry(
        habitId: habitId,
        date: targetDate,
        value: currentVal >= habit.targetValue ? 0.0 : habit.targetValue,
        keepExistingNote: true,
      );
    } else if (habit.trackingType == TrackingType.count) {
      final next = currentVal >= habit.targetValue ? 0.0 : currentVal + 1.0;
      await setEntry(
        habitId: habitId,
        date: targetDate,
        value: next,
        keepExistingNote: true,
      );
    } else {
      final next = currentVal >= habit.targetValue
          ? 0.0
          : double.parse(
              (currentVal + (habit.targetValue / 4))
                  .clamp(0, habit.targetValue)
                  .toStringAsFixed(1),
            );
      await setEntry(
        habitId: habitId,
        date: targetDate,
        value: next,
        keepExistingNote: true,
      );
    }
  }

  Future<void> clearEntry({
    required String habitId,
    required DateTime date,
  }) async {
    final idx = _habits.indexWhere((h) => h.id == habitId);
    if (idx == -1) return;
    final habit = _habits[idx];
    final key = formatDateKey(dateOnly(date));
    if (!habit.entries.containsKey(key)) return;

    final now = DateTime.now().toUtc();
    final newEntries = Map<String, HabitEntry>.from(habit.entries);
    final existing = newEntries[key]!;
    newEntries[key] = existing.copyWith(
      value: 0.0,
      deletedAt: now,
      updatedAt: now,
    );
    _habits[idx] = habit.copyWith(entries: newEntries, updatedAt: now);
    notifyListeners();
    await _persistHabits();
    _syncNotifications();
    _markDirtyAndScheduleSync();
  }

  Future<void> setEntry({
    required String habitId,
    required DateTime date,
    required double value,
    EntryKind entryKind = EntryKind.progress,
    String? triggerTag,
    String? note,
    bool keepExistingNote = false,
  }) async {
    final idx = _habits.indexWhere((h) => h.id == habitId);
    if (idx == -1) return;

    final wasPerfectToday = isTodayPerfect;
    final habit = _habits[idx];
    final normalizedDate = dateOnly(date);
    final key = formatDateKey(normalizedDate);
    final now = DateTime.now().toUtc();
    final existing = habit.entries[key];
    final trimmedNote = note?.trim();
    final finalNote = keepExistingNote
        ? existing?.note
        : (trimmedNote == null || trimmedNote.isEmpty
            ? null
            : _clampLen(trimmedNote, 2000));

    // Resolve entryKind cleanly for Quit habits
    var resolvedKind = entryKind;
    if (habit.isQuit && entryKind == EntryKind.progress && value >= 1.0) {
      resolvedKind = EntryKind.slip;
    }

    final newEntries = Map<String, HabitEntry>.from(habit.entries);
    newEntries[key] = HabitEntry(
      id: existing?.id ?? '${habitId}_$key',
      habitId: habitId,
      date: key,
      value: value < 0 ? 0.0 : value,
      entryKind: resolvedKind,
      triggerTag: triggerTag ?? (keepExistingNote ? existing?.triggerTag : null),
      note: finalNote,
      deletedAt: null,
      updatedAt: now,
    );

    DateTime? updatedLastSlip = habit.lastSlipAt;
    if (habit.isQuit && resolvedKind == EntryKind.slip) {
      final isToday = normalizedDate == dateOnly(DateTime.now());
      final slipMoment = isToday
          ? now
          : DateTime(
              normalizedDate.year,
              normalizedDate.month,
              normalizedDate.day,
              23,
              59,
            ).toUtc();
      if (updatedLastSlip == null || slipMoment.isAfter(updatedLastSlip)) {
        updatedLastSlip = slipMoment;
      }
    }

    _habits[idx] = habit.copyWith(
      entries: newEntries,
      lastSlipAt: updatedLastSlip,
      updatedAt: now,
    );

    await _reconcileStreakShields();

    final updatedHabit = _habits[idx];
    final isToday = normalizedDate == dateOnly(DateTime.now());
    final completedTodayNow = updatedHabit.isCompletedOn(normalizedDate);

    // Auto-cancel today's pending alarm the moment this habit reaches 100% today!
    if (isToday && completedTodayNow) {
      unawaited(
        NotificationService.instance.cancelHabitTodayNotification(habitId),
      );
    }

    // Harmonic ascending haptics
    if (!wasPerfectToday && isTodayPerfect) {
      _celebrationCounter++;
      _playCelebratoryHapticPulse();
    } else if (completedTodayNow) {
      HapticFeedback.mediumImpact();
    } else {
      HapticFeedback.lightImpact();
    }

    notifyListeners();
    await _persistHabits();
    _syncNotifications();
    _markDirtyAndScheduleSync();
  }

  // ── Cloud Auth, Jittered Delta Sync & Account Lifecycle ───────────────────

  Future<void> register({
    required String email,
    required String password,
    required String name,
  }) async {
    final session =
        await _api.register(email: email, password: password, name: name);
    await _saveSession(session);
    await syncNow(forceFullUpload: true);
  }

  Future<void> login({
    required String email,
    required String password,
  }) async {
    final session = await _api.login(email: email, password: password);
    await _saveSession(session);
    await syncNow(forceFullUpload: true);
  }

  Future<void> loginWithFirebaseToken(String idToken) async {
    final session = await _api.loginWithFirebase(idToken);
    await _saveSession(session);
    await syncNow(forceFullUpload: true);
  }

  Future<String?> requestPasswordReset(String email) =>
      _api.requestPasswordReset(email);

  Future<void> confirmPasswordReset({
    required String email,
    required String resetToken,
    required String newPassword,
  }) =>
      _api.confirmPasswordReset(
        email: email,
        resetToken: resetToken,
        newPassword: newPassword,
      );

  /// Permanently deletes the user's cloud account + server rows while keeping
  /// offline device habits safe (or clearing auth session).
  Future<void> deleteCloudAccount() async {
    if (!isSignedIn || _accessToken == null) return;
    try {
      await _api.deleteAccount(_accessToken!);
    } on ApiException catch (e) {
      if (e.statusCode == 401 && _refreshToken != null) {
        final refreshed = await _api.refresh(_refreshToken!);
        await _saveSession(refreshed);
        await _api.deleteAccount(_accessToken!);
      } else {
        rethrow;
      }
    }
    await signOut();
  }

  Future<void> _saveSession(AuthSession session) async {
    _accessToken = session.accessToken;
    _refreshToken = session.refreshToken;
    _user = session.user;
    _syncError = null;
    notifyListeners();

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kAccessTokenKey, session.accessToken);
    await prefs.setString(_kRefreshTokenKey, session.refreshToken);
    await prefs.setString(_kUserKey, jsonEncode(session.user.toJson()));
  }

  Future<void> signOut() async {
    _syncDebounce?.cancel();
    _jitteredBgTimer?.cancel();
    _accessToken = null;
    _refreshToken = null;
    _user = null;
    _lastSyncedAt = null;
    _syncCursor = null;
    _dirtySince = null;
    _syncStatus = SyncStatus.offline;
    _syncError = null;
    notifyListeners();

    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kAccessTokenKey);
    await prefs.remove(_kRefreshTokenKey);
    await prefs.remove(_kUserKey);
    await prefs.remove(_kLastSyncKey);
    await prefs.remove(_kSyncCursorKey);
    await prefs.remove(_kDirtyPayloadSinceKey);
  }

  Future<bool> checkServerHealth() => _api.checkHealth();

  /// Coalesces rapid foreground check-in taps with a 5-second debounce so
  /// 1M+ devices never hammer `/api/v1/sync` per tap or on `:00` alarm boundaries.
  void _markDirtyAndScheduleSync() {
    _dirtySince ??= DateTime.now().toUtc().subtract(const Duration(seconds: 2));
    SharedPreferences.getInstance().then((prefs) {
      if (_dirtySince != null) {
        prefs.setString(_kDirtyPayloadSinceKey, _dirtySince!.toIso8601String());
      }
    });

    if (!isSignedIn) return;
    _syncDebounce?.cancel();
    _syncDebounce = Timer(const Duration(seconds: 5), () {
      unawaited(syncNow(silent: true));
    });
  }

  /// Adds 0–180s random jitter on cold boot / background resume syncs to prevent
  /// top-of-hour thundering herds across millions of devices.
  void scheduleJitteredBackgroundSync() {
    if (!isSignedIn) return;
    _jitteredBgTimer?.cancel();
    final jitterSeconds = Random().nextInt(181); // 0..180s
    _jitteredBgTimer = Timer(Duration(seconds: jitterSeconds), () {
      unawaited(syncNow(silent: true));
    });
  }

  Future<void> syncNow({
    bool silent = false,
    bool forceFullUpload = false,
  }) async {
    if (!isSignedIn || _accessToken == null) return;
    _syncDebounce?.cancel();
    _syncStatus = SyncStatus.syncing;
    _syncError = null;
    notifyListeners();

    try {
      final sendFull = forceFullUpload || _syncCursor == null;
      final threshold =
          _dirtySince ?? _lastSyncedAt?.subtract(const Duration(minutes: 2));

      final upsertedHabits = sendFull || threshold == null
          ? List<Habit>.from(_habits)
          : _habits.where((h) => !h.updatedAt.isBefore(threshold)).toList();

      final upsertedEntries = <HabitEntry>[];
      for (final h in _habits) {
        for (final e in h.entries.values) {
          if (sendFull || threshold == null || !e.updatedAt.isBefore(threshold)) {
            upsertedEntries.add(e);
          }
        }
      }

      final deletedIds = _habits
          .where((h) => h.deletedAt != null)
          .map((h) => h.id)
          .toList();

      final syncStartMoment = DateTime.now().toUtc();
      String? activeCursor = sendFull ? null : _syncCursor;
      var pageLoops = 0;

      do {
        SyncResult result;
        try {
          result = await _api.sync(
            accessToken: _accessToken!,
            upsertedHabits: pageLoops == 0 ? upsertedHabits : const [],
            upsertedEntries: pageLoops == 0 ? upsertedEntries : const [],
            deletedHabitIds: pageLoops == 0 ? deletedIds : const [],
            cursor: activeCursor,
            lastSyncedAt: _lastSyncedAt,
          );
        } on ApiException catch (e) {
          if (e.statusCode == 401 && _refreshToken != null) {
            final refreshed = await _api.refresh(_refreshToken!);
            await _saveSession(refreshed);
            result = await _api.sync(
              accessToken: _accessToken!,
              upsertedHabits: pageLoops == 0 ? upsertedHabits : const [],
              upsertedEntries: pageLoops == 0 ? upsertedEntries : const [],
              deletedHabitIds: pageLoops == 0 ? deletedIds : const [],
              cursor: activeCursor,
              lastSyncedAt: _lastSyncedAt,
            );
          } else {
            rethrow;
          }
        }

        if (result.isDelta) {
          _applyDeltaMerge(result.habits, result.entries);
          activeCursor = result.nextCursor;
          _syncCursor = result.nextCursor;
        } else {
          // Legacy v1 full-state server response compatibility
          _habits
            ..clear()
            ..addAll(result.habits);
        }

        _lastSyncedAt = result.serverTime;
        pageLoops++;
        if (!result.hasMore || pageLoops >= 10) break;
      } while (true);

      _dirtySince = null;
      _syncStatus = SyncStatus.synced;
      await _persistHabits();
      _syncNotifications();

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kLastSyncKey, _lastSyncedAt!.toIso8601String());
      if (_syncCursor != null) {
        await prefs.setString(_kSyncCursorKey, _syncCursor!);
      }
      if (_dirtySince == null || _dirtySince!.isBefore(syncStartMoment)) {
        await prefs.remove(_kDirtyPayloadSinceKey);
      }
    } catch (e) {
      _syncStatus = SyncStatus.error;
      _syncError = e.toString();
      if (!silent) rethrow;
    } finally {
      notifyListeners();
    }
  }

  void _applyDeltaMerge(List<Habit> deltaHabits, List<HabitEntry> deltaEntries) {
    final byId = {for (final h in _habits) h.id: h};

    for (final incoming in deltaHabits) {
      final local = byId[incoming.id];
      if (local == null) {
        byId[incoming.id] = incoming;
      } else {
        // Preserve existing entries map when delta habit header doesn't embed full entries
        final mergedEntries = Map<String, HabitEntry>.from(local.entries);
        for (final e in incoming.entries.values) {
          final existingE = mergedEntries[e.date];
          if (existingE == null || !e.updatedAt.isBefore(existingE.updatedAt)) {
            mergedEntries[e.date] = e;
          }
        }
        if (!incoming.updatedAt.isBefore(local.updatedAt) ||
            incoming.syncSeq >= local.syncSeq) {
          byId[incoming.id] = incoming.copyWith(entries: mergedEntries);
        } else {
          byId[incoming.id] = local.copyWith(entries: mergedEntries);
        }
      }
    }

    for (final e in deltaEntries) {
      final target = byId[e.habitId];
      if (target == null) continue;
      final mergedEntries = Map<String, HabitEntry>.from(target.entries);
      final existingE = mergedEntries[e.date];
      if (existingE == null ||
          !e.updatedAt.isBefore(existingE.updatedAt) ||
          e.syncSeq >= existingE.syncSeq) {
        if (e.deletedAt != null) {
          mergedEntries.remove(e.date);
        } else {
          mergedEntries[e.date] = e;
        }
        byId[e.habitId] = target.copyWith(entries: mergedEntries);
      }
    }

    _habits
      ..clear()
      ..addAll(byId.values);
  }

  // ── Backup & Competitor Export / Import (To-Done JSON, HabitKit JSON, Loop CSV) ──

  String exportBackupJson() {
    return const JsonEncoder.withIndent('  ').convert({
      'app': 'To-Done',
      'version': 2,
      'exported_at': DateTime.now().toUtc().toIso8601String(),
      'habits': _habits
          .where((h) => h.deletedAt == null)
          .map((h) => h.toJson())
          .toList(),
    });
  }

  /// Auto-detects To-Done JSON, HabitKit JSON, and Loop Habit Tracker CSV,
  /// automatically merging duplicate habits by ID or normalized name.
  Future<int> importBackupJson(String rawInput) async {
    final parsedHabits = UniversalImportService.parseAnyFormat(rawInput);
    if (parsedHabits.isEmpty) {
      throw const FormatException('No habits found in backup.');
    }

    final byId = {for (final h in _habits) h.id: h};
    final idByNormalizedName = <String, String>{
      for (final h in _habits)
        if (h.deletedAt == null) h.name.trim().toLowerCase(): h.id,
    };

    var count = 0;
    final now = DateTime.now().toUtc();

    for (final imported in parsedHabits) {
      final normName = imported.name.trim().toLowerCase();
      final matchedId = byId.containsKey(imported.id)
          ? imported.id
          : idByNormalizedName[normName];

      if (matchedId != null && byId.containsKey(matchedId)) {
        // Merge imported entries into existing habit without losing history
        final existing = byId[matchedId]!;
        final mergedEntries = Map<String, HabitEntry>.from(existing.entries);
        for (final entry in imported.entries.values) {
          final cur = mergedEntries[entry.date];
          if (cur == null || entry.value > cur.value) {
            mergedEntries[entry.date] = HabitEntry(
              id: '${matchedId}_${entry.date}',
              habitId: matchedId,
              date: entry.date,
              value: entry.value,
              entryKind: entry.entryKind,
              triggerTag: entry.triggerTag,
              note: entry.note ?? cur?.note,
              updatedAt: now,
            );
          }
        }
        final earliestCreated = imported.createdAt.isBefore(existing.createdAt)
            ? imported.createdAt
            : existing.createdAt;
        byId[matchedId] = Habit(
          id: existing.id,
          name: existing.name,
          description: existing.description.isNotEmpty
              ? existing.description
              : imported.description,
          icon: existing.icon,
          colorHex: existing.colorHex,
          trackingType: existing.trackingType,
          habitMode: existing.habitMode,
          targetValue: existing.targetValue,
          unit: existing.unit,
          frequencyType: existing.frequencyType,
          frequencyTarget: existing.frequencyTarget,
          frequencyDays: existing.frequencyDays,
          category: existing.category,
          reminderTime: existing.reminderTime,
          quitStartedAt: existing.quitStartedAt,
          lastSlipAt: existing.lastSlipAt,
          streakShields: existing.streakShields,
          lastShieldMilestone: existing.lastShieldMilestone,
          pausedUntil: existing.pausedUntil,
          healthMetric: existing.healthMetric,
          sortOrder: existing.sortOrder,
          isArchived: false,
          createdAt: earliestCreated,
          updatedAt: now,
          entries: mergedEntries,
        );
      } else {
        byId[imported.id] = imported.copyWith(updatedAt: now);
        idByNormalizedName[normName] = imported.id;
      }
      count++;
    }

    _habits
      ..clear()
      ..addAll(byId.values);
    await _reconcileStreakShields();
    notifyListeners();
    await _persistHabits();
    _syncNotifications();
    _markDirtyAndScheduleSync();
    return count;
  }

  static ThemeMode _parseThemeMode(String raw) {
    switch (raw) {
      case 'light':
        return ThemeMode.light;
      case 'system':
        return ThemeMode.system;
      default:
        return ThemeMode.dark;
    }
  }

  static String _serializeThemeMode(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.light:
        return 'light';
      case ThemeMode.system:
        return 'system';
      case ThemeMode.dark:
        return 'dark';
    }
  }

  static DashboardLayout _parseLayout(String raw) {
    switch (raw) {
      case 'compact':
        return DashboardLayout.compact;
      case 'weekly':
        return DashboardLayout.weekly;
      default:
        return DashboardLayout.classic;
    }
  }
}

class HabitStoreScope extends InheritedNotifier<HabitStore> {
  const HabitStoreScope({
    super.key,
    required HabitStore store,
    required super.child,
  }) : super(notifier: store);

  static HabitStore of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<HabitStoreScope>();
    assert(scope != null, 'HabitStoreScope not found in widget tree');
    return scope!.notifier!;
  }
}
