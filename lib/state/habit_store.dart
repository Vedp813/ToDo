import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../config.dart';
import '../models/habit.dart';
import '../services/api_client.dart';
import '../services/home_widget_service.dart';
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
  static const _kOnboardedKey = 'discipline.onboarded.v1';
  static const _kDismissedBackupBannerKey = 'todone.dismissed_backup_banner.v1';
  static const _kPureBlackOledKey = 'todone.pure_black_oled.v1';
  static const _kThemePresetKey = 'todone.theme_preset.v1';
  static const _kSmartDigestEnabledKey = 'todone.smart_digest_enabled.v1';
  static const _kSmartDigestTimeKey = 'todone.smart_digest_time.v1';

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
  int _celebrationCounter = 0;

  late final ApiClient _api;
  String? _accessToken;
  String? _refreshToken;
  UserProfile? _user;
  DateTime? _lastSyncedAt;
  SyncStatus _syncStatus = SyncStatus.offline;
  String? _syncError;
  bool _initialized = false;
  Timer? _syncDebounce;

  HabitStore() {
    _api = ApiClient(baseUrl: defaultApiBaseUrl);
    unawaited(_init());
  }

  bool get isInitialized => _initialized;
  bool get hasCompletedOnboarding => _hasCompletedOnboarding;
  bool get dismissedBackupBanner => _dismissedBackupBanner;
  bool get pureBlackOled => _pureBlackOled;
  TodoThemePreset get themePreset => _themePreset;
  bool get smartDigestEnabled => _smartDigestEnabled;
  String get smartDigestTime => _smartDigestTime;
  int get celebrationCounter => _celebrationCounter;
  ThemeMode get themeMode => _themeMode;
  DashboardLayout get layout => _layout;
  int get weekStartDay => _weekStartDay;
  String get selectedCategory => _selectedCategory;
  UserProfile? get user => _user;
  bool get isSignedIn => _accessToken != null && _user != null;
  DateTime? get lastSyncedAt => _lastSyncedAt;
  SyncStatus get syncStatus => _syncStatus;
  String? get syncError => _syncError;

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
      }

      _syncNotifications();
      unawaited(
        HomeWidgetService.instance.syncWidgets(_habits, weekStartDay: _weekStartDay),
      );
      unawaited(syncFromHomeWidget());

      if (isSignedIn) {
        _syncStatus = SyncStatus.synced;
        unawaited(syncNow(silent: true));
      }
    } catch (e) {
      debugPrint('HabitStore init error: $e');
    } finally {
      _initialized = true;
      notifyListeners();
    }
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
    _scheduleSync();
  }

  void _syncNotifications() {
    unawaited(
      NotificationService.instance.syncHabitReminders(
        _habits,
        smartDigestEnabled: _smartDigestEnabled,
        smartDigestTime: _smartDigestTime,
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
        if (!wasPerfectToday && isTodayPerfect) {
          _celebrationCounter++;
        }
        notifyListeners();
        _syncNotifications();
        _scheduleSync();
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
    String colorHex = '#FF6B4A',
    TrackingType trackingType = TrackingType.boolean,
    HabitMode habitMode = HabitMode.build,
    double targetValue = 1.0,
    String unit = '',
    FrequencyType frequencyType = FrequencyType.daily,
    int frequencyTarget = 7,
    List<int> frequencyDays = const [1, 2, 3, 4, 5, 6, 7],
    String category = 'General',
    String? reminderTime,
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
      sortOrder: allActiveHabits.length,
      createdAt: now,
      updatedAt: now,
    );
    _habits.add(habit);
    notifyListeners();
    await _persistHabits();
    _syncNotifications();
    _scheduleSync();
    return habit;
  }

  Future<void> updateHabit(Habit updated) async {
    final idx = _habits.indexWhere((h) => h.id == updated.id);
    if (idx == -1) return;
    _habits[idx] = updated.copyWith(updatedAt: DateTime.now().toUtc());
    notifyListeners();
    await _persistHabits();
    _syncNotifications();
    _scheduleSync();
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
    _scheduleSync();
  }

  Future<void> deleteHabit(String habitId) async {
    final idx = _habits.indexWhere((h) => h.id == habitId);
    if (idx == -1) return;
    final now = DateTime.now().toUtc();
    _habits[idx] = _habits[idx].copyWith(deletedAt: now, updatedAt: now);
    notifyListeners();
    await _persistHabits();
    _syncNotifications();
    _scheduleSync();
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
    _scheduleSync();
  }

  Future<void> quickAction(String habitId, {DateTime? date}) async {
    final idx = _habits.indexWhere((h) => h.id == habitId);
    if (idx == -1) return;
    final habit = _habits[idx];
    final targetDate = dateOnly(date ?? DateTime.now());
    final currentVal = habit.valueForDate(targetDate);

    if (habit.isQuit) {
      await setEntry(
        habitId: habitId,
        date: targetDate,
        value: currentVal >= 1.0 ? 0.0 : 1.0,
        keepExistingNote: true,
      );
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

  Future<void> setEntry({
    required String habitId,
    required DateTime date,
    required double value,
    String? note,
    bool keepExistingNote = false,
  }) async {
    final idx = _habits.indexWhere((h) => h.id == habitId);
    if (idx == -1) return;

    final wasPerfectToday = isTodayPerfect;
    final habit = _habits[idx];
    final key = formatDateKey(dateOnly(date));
    final now = DateTime.now().toUtc();
    final existing = habit.entries[key];
    final trimmedNote = note?.trim();
    final finalNote = keepExistingNote
        ? existing?.note
        : (trimmedNote == null || trimmedNote.isEmpty
            ? null
            : _clampLen(trimmedNote, 2000));

    final newEntries = Map<String, HabitEntry>.from(habit.entries);
    newEntries[key] = HabitEntry(
      id: existing?.id ?? '${habitId}_$key',
      habitId: habitId,
      date: key,
      value: value < 0 ? 0.0 : value,
      note: finalNote,
      updatedAt: now,
    );

    _habits[idx] = habit.copyWith(entries: newEntries, updatedAt: now);

    if (!wasPerfectToday && isTodayPerfect) {
      _celebrationCounter++;
    }

    notifyListeners();
    await _persistHabits();
    _syncNotifications();
    _scheduleSync();
  }

  // ── Cloud Auth & Sync ─────────────────────────────────────────────────────

  Future<void> register({
    required String email,
    required String password,
    required String name,
  }) async {
    final session =
        await _api.register(email: email, password: password, name: name);
    await _saveSession(session);
    await syncNow();
  }

  Future<void> login({
    required String email,
    required String password,
  }) async {
    final session = await _api.login(email: email, password: password);
    await _saveSession(session);
    await syncNow();
  }

  Future<void> loginWithFirebaseToken(String idToken) async {
    final session = await _api.loginWithFirebase(idToken);
    await _saveSession(session);
    await syncNow();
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
    _accessToken = null;
    _refreshToken = null;
    _user = null;
    _lastSyncedAt = null;
    _syncStatus = SyncStatus.offline;
    _syncError = null;
    notifyListeners();

    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kAccessTokenKey);
    await prefs.remove(_kRefreshTokenKey);
    await prefs.remove(_kUserKey);
    await prefs.remove(_kLastSyncKey);
  }

  Future<bool> checkServerHealth() => _api.checkHealth();

  void _scheduleSync() {
    if (!isSignedIn) return;
    _syncDebounce?.cancel();
    _syncDebounce = Timer(const Duration(seconds: 3), () {
      unawaited(syncNow(silent: true));
    });
  }

  Future<void> syncNow({bool silent = false}) async {
    if (!isSignedIn || _accessToken == null) return;
    _syncDebounce?.cancel();
    _syncStatus = SyncStatus.syncing;
    _syncError = null;
    notifyListeners();

    try {
      SyncResult result;
      try {
        result = await _api.sync(
          accessToken: _accessToken!,
          habits: _habits,
          lastSyncedAt: _lastSyncedAt,
        );
      } on ApiException catch (e) {
        if (e.statusCode == 401 && _refreshToken != null) {
          final refreshed = await _api.refresh(_refreshToken!);
          await _saveSession(refreshed);
          result = await _api.sync(
            accessToken: _accessToken!,
            habits: _habits,
            lastSyncedAt: _lastSyncedAt,
          );
        } else {
          rethrow;
        }
      }

      _habits
        ..clear()
        ..addAll(result.habits);
      _lastSyncedAt = result.serverTime;
      _syncStatus = SyncStatus.synced;
      await _persistHabits();
      _syncNotifications();
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kLastSyncKey, _lastSyncedAt!.toIso8601String());
    } catch (e) {
      _syncStatus = SyncStatus.error;
      _syncError = e.toString();
      if (!silent) rethrow;
    } finally {
      notifyListeners();
    }
  }

  // ── Backup Export / Import ────────────────────────────────────────────────

  String exportBackupJson() {
    return const JsonEncoder.withIndent('  ').convert({
      'app': 'To-Done',
      'version': 1,
      'exported_at': DateTime.now().toUtc().toIso8601String(),
      'habits': _habits
          .where((h) => h.deletedAt == null)
          .map((h) => h.toJson())
          .toList(),
    });
  }

  Future<int> importBackupJson(String rawJson) async {
    final decoded = jsonDecode(rawJson);
    final rawList =
        decoded is Map<String, dynamic> ? decoded['habits'] : decoded;
    if (rawList is! List) {
      throw const FormatException('Invalid backup JSON format');
    }

    final existingById = {for (final h in _habits) h.id: h};
    var count = 0;
    for (final item in rawList) {
      if (item is Map<String, dynamic>) {
        final imported = Habit.fromJson(item);
        existingById[imported.id] = imported;
        count++;
      }
    }
    _habits
      ..clear()
      ..addAll(existingById.values);
    notifyListeners();
    await _persistHabits();
    _syncNotifications();
    _scheduleSync();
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
