import 'dart:async';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/login_service.dart';
import '../services/routine_service.dart';
import '../components/habit_widgets.dart';
import '../components/undo_snackbar.dart';
import '../theme.dart';
import 'login_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  static const Duration _syncDebounce = Duration(minutes: 5);
  static const List<String> _weekdayKeys = [
    'monday',
    'tuesday',
    'wednesday',
    'thursday',
    'friday',
    'saturday',
    'sunday',
  ];

  static const Map<String, String> _weekdayTitles = {
    'monday': 'MON',
    'tuesday': 'TUE',
    'wednesday': 'WED',
    'thursday': 'THU',
    'friday': 'FRI',
    'saturday': 'SAT',
    'sunday': 'SUN',
  };

  bool _loading = true;
  bool _applyingCopy = false;
  bool _showInlineAddTask = false;
  bool _syncInFlight = false;
  bool _syncPending = false;
  String _name = '';
  int _editingDayIndex = 0;
  int? _editingTaskIndex;
  String? _editingTaskDay;
  final TextEditingController _nameController = TextEditingController();
  final FocusNode _nameFocusNode = FocusNode();
  final TextEditingController _editTaskController = TextEditingController();
  final Map<String, List<String>> _todosByDay = {
    for (final day in _weekdayKeys) day: <String>[],
  };
  final Set<String> _copyTargets = <String>{};
  final TextEditingController _inlineTaskController = TextEditingController();
  final Map<String, String> _lastSyncedTodosByDay = {};
  final Set<String> _pendingSyncDays = <String>{};
  Timer? _syncTimer;

  @override
  void initState() {
    super.initState();
    _loadProfileData();
  }

  @override
  void dispose() {
    _syncTimer?.cancel();
    _nameController.dispose();
    _nameFocusNode.dispose();
    _editTaskController.dispose();
    _inlineTaskController.dispose();
    super.dispose();
  }

  String _normalizeDayKey(String raw) {
    final key = raw.trim().toLowerCase();
    const aliases = {
      'mon': 'monday',
      'monday': 'monday',
      'tue': 'tuesday',
      'tues': 'tuesday',
      'tuesday': 'tuesday',
      'wed': 'wednesday',
      'wednesday': 'wednesday',
      'thu': 'thursday',
      'thur': 'thursday',
      'thurs': 'thursday',
      'thursday': 'thursday',
      'fri': 'friday',
      'friday': 'friday',
      'sat': 'saturday',
      'saturday': 'saturday',
      'sun': 'sunday',
      'sunday': 'sunday',
    };
    return aliases[key] ?? '';
  }

  String _dayTodoSignature(String day) {
    return jsonEncode(_todosByDay[day] ?? const <String>[]);
  }

  Future<void> _loadProfileData() async {
    final prefs = await SharedPreferences.getInstance();
    String resolvedName = '';
    Map<String, List<String>> todos = {
      for (final day in _weekdayKeys) day: <String>[],
    };

    final cachedRaw = prefs.getString('auth_profile');
    if (cachedRaw != null && cachedRaw.isNotEmpty) {
      try {
        final decoded = jsonDecode(cachedRaw);
        if (decoded is Map<String, dynamic>) {
          final cachedName = decoded['name'];
          if (cachedName is String && cachedName.trim().isNotEmpty) {
            resolvedName = cachedName.trim();
          }
          final rawTodos = decoded['todos'];
          if (rawTodos is Map<String, dynamic>) {
            rawTodos.forEach((key, value) {
              final normalized = _normalizeDayKey(key);
              if (normalized.isEmpty) return;
              final list = (value is List ? value : const [])
                  .map((e) => e.toString().trim())
                  .where((e) => e.isNotEmpty)
                  .toList();
              todos[normalized] = List<String>.from(list);
            });
          }
        }
      } catch (_) {}
    }

    final token = prefs.getString('bearer_token');
    if (token != null && token.isNotEmpty) {
      try {
        final fresh = await ApiService.loginWithFirebaseToken(token);
        if (fresh.name.trim().isNotEmpty) {
          resolvedName = fresh.name.trim();
        }
        final freshTodos = {for (final day in _weekdayKeys) day: <String>[]};
        fresh.todos.forEach((key, value) {
          final normalized = _normalizeDayKey(key);
          if (normalized.isEmpty) return;
          freshTodos[normalized] = value
              .map((e) => e.trim())
              .where((e) => e.isNotEmpty)
              .toList();
        });
        todos = freshTodos;
        await prefs.setString('auth_profile', jsonEncode(fresh.toJson()));
      } catch (_) {}
    }

    if (resolvedName.isEmpty) {
      final user = FirebaseAuth.instance.currentUser;
      final firebaseName = user?.displayName ?? '';
      if (firebaseName.isNotEmpty) {
        resolvedName = firebaseName;
      } else {
        final email = user?.email ?? '';
        resolvedName = email.isNotEmpty ? email.split('@').first : '';
      }
    }

    if (!mounted) return;
    setState(() {
      _name = resolvedName;
      _nameController.text = resolvedName;
      _todosByDay
        ..clear()
        ..addAll(todos);
      _lastSyncedTodosByDay
        ..clear()
        ..addEntries(
          _weekdayKeys.map((day) => MapEntry(day, _dayTodoSignature(day))),
        );
      _loading = false;
    });
  }

  Future<void> _persistAuthProfile() async {
    final prefs = await SharedPreferences.getInstance();
    Map<String, dynamic> profile = {};
    final raw = prefs.getString('auth_profile');
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          profile = Map<String, dynamic>.from(decoded);
        }
      } catch (_) {}
    }
    profile['name'] = _name;
    profile['todos'] = {
      for (final day in _weekdayKeys)
        day: List<String>.from(_todosByDay[day] ?? const <String>[]),
    };
    await prefs.setString('auth_profile', jsonEncode(profile));
  }

  Future<void> _saveNameInline() async {
    final updated = _nameController.text.trim();
    if (updated == _name) return;
    setState(() => _name = updated);
    await _persistAuthProfile();
  }

  void _dismissNameEditor() {
    if (!_nameFocusNode.hasFocus) return;
    _nameFocusNode.unfocus();
    unawaited(_saveNameInline());
  }

  void _scheduleRoutineSyncDay(
    String day, {
    Duration delay = _syncDebounce,
  }) {
    final currentSignature = _dayTodoSignature(day);
    if (_lastSyncedTodosByDay[day] == currentSignature) {
      return;
    }
    _pendingSyncDays.add(day);
    _syncTimer?.cancel();
    _syncTimer = Timer(delay, () {
      unawaited(_flushRoutineSyncDays());
    });
  }

  Future<void> _flushRoutineSyncDays() async {
    _syncTimer?.cancel();
    _syncTimer = null;
    if (_syncInFlight) {
      _syncPending = true;
      return;
    }
    _syncInFlight = true;

    try {
      final days = _pendingSyncDays.toList();
      _pendingSyncDays.clear();
      if (days.isEmpty) return;

      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('bearer_token');
      final service = RoutineService();

      for (final day in days) {
        final signature = _dayTodoSignature(day);
        if (_lastSyncedTodosByDay[day] == signature) {
          continue;
        }
        final todo = List<String>.from(_todosByDay[day] ?? const <String>[]);
        final resp = await service.setRoutine(
          weekdays: [day],
          todo: todo,
          token: token,
        );
        if (resp.statusCode >= 200 && resp.statusCode < 300) {
          _lastSyncedTodosByDay[day] = signature;
        }
      }
      await _persistAuthProfile();
    } catch (_) {
      // Keep local state and retry on the next edit.
    } finally {
      _syncInFlight = false;
      if (_syncPending) {
        _syncPending = false;
        unawaited(_flushRoutineSyncDays());
      }
    }
  }

  void _commitPendingTaskInput() {
    if (!_showInlineAddTask) return;
    final text = _inlineTaskController.text.trim();
    if (text.isNotEmpty) {
      final day = _weekdayKeys[_editingDayIndex];
      setState(() {
        _todosByDay[day] = [...?_todosByDay[day], text];
        _editingTaskIndex = null;
        _editingTaskDay = null;
        _editTaskController.clear();
        _inlineTaskController.clear();
        _showInlineAddTask = false;
      });
      _scheduleRoutineSyncDay(day);
      return;
    }
    setState(() => _showInlineAddTask = false);
  }

  void _startEditTask(int index) {
    final day = _weekdayKeys[_editingDayIndex];
    final tasks = _todosByDay[day] ?? const <String>[];
    if (index < 0 || index >= tasks.length) return;
    setState(() {
      _editingTaskDay = day;
      _editingTaskIndex = index;
      _showInlineAddTask = false;
      _editTaskController.text = tasks[index];
      _editTaskController.selection = TextSelection.fromPosition(
        TextPosition(offset: _editTaskController.text.length),
      );
    });
  }

  void _submitTaskEdit(String day, int index, String value) {
    final updated = value.trim();
    final tasks = [...?_todosByDay[day]];
    if (index < 0 || index >= tasks.length) return;

    setState(() {
      if (updated.isNotEmpty) {
        tasks[index] = updated;
        _todosByDay[day] = tasks;
      }
      _editingTaskIndex = null;
      _editingTaskDay = null;
      _editTaskController.clear();
    });

    if (updated.isNotEmpty) {
      _scheduleRoutineSyncDay(day);
    }
  }

  void _removeTask(int index) {
    final day = _weekdayKeys[_editingDayIndex];
    final tasks = [...?_todosByDay[day]];
    if (index < 0 || index >= tasks.length) return;
    final removedTask = tasks[index];
    setState(() {
      tasks.removeAt(index);
      _todosByDay[day] = tasks;
      if (_editingTaskDay == day) {
        if (_editingTaskIndex == index) {
          _editingTaskIndex = null;
          _editingTaskDay = null;
          _editTaskController.clear();
        } else if (_editingTaskIndex != null && _editingTaskIndex! > index) {
          _editingTaskIndex = _editingTaskIndex! - 1;
        }
      }
    });
    _scheduleRoutineSyncDay(day);

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        UndoSnackBar(
          context: context,
          message: 'Task deleted',
          onUndo: () {
            setState(() {
              final current = [...?_todosByDay[day]];
              current.insert(index, removedTask);
              _todosByDay[day] = current;
            });
            _scheduleRoutineSyncDay(day);
          },
        ),
      );
  }

  Future<void> _applyCopy() async {
    if (_applyingCopy) return;
    final colors = AppPalette.of(context);
    final sourceDay = _weekdayKeys[_editingDayIndex];
    final sourceTasks = List<String>.from(
      _todosByDay[sourceDay] ?? const <String>[],
    );
    if (_copyTargets.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Select at least one target day',
            style: TextStyle(color: colors.text),
          ),
          backgroundColor: colors.surface,
        ),
      );
      return;
    }

    setState(() => _applyingCopy = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('bearer_token');
      final sourceSignature = jsonEncode(sourceTasks);
      final targets = _copyTargets
          .where(
            (day) =>
                (_lastSyncedTodosByDay[day] ?? _dayTodoSignature(day)) !=
                sourceSignature,
          )
          .toList();

      if (targets.isEmpty) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Selected days are already up to date',
              style: TextStyle(color: colors.text),
            ),
            backgroundColor: colors.surface,
          ),
        );
        return;
      }

      final resp = await RoutineService().setRoutine(
        weekdays: targets,
        todo: sourceTasks,
        token: token,
      );
      if (!mounted) return;
      if (resp.statusCode >= 200 && resp.statusCode < 300) {
        setState(() {
          for (final day in targets) {
            _todosByDay[day] = List<String>.from(sourceTasks);
            _lastSyncedTodosByDay[day] = sourceSignature;
          }
          _copyTargets.clear();
        });
        await _persistAuthProfile();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Applied tasks to selected days',
              style: TextStyle(color: colors.text),
            ),
            backgroundColor: colors.surface,
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Could not apply weekly copy',
              style: TextStyle(color: colors.text),
            ),
            backgroundColor: colors.surface,
          ),
        );
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Network error while applying',
            style: TextStyle(color: colors.text),
          ),
          backgroundColor: colors.surface,
        ),
      );
    } finally {
      if (mounted) setState(() => _applyingCopy = false);
    }
  }

  Future<void> _logout(BuildContext context) async {
    final colors = AppPalette.of(context);
    try {
      await FirebaseAuth.instance.signOut();
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('bearer_token');
      await prefs.remove('auth_profile');
      if (context.mounted) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const LoginScreen()),
        );
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Logout failed',
              style: TextStyle(color: colors.text),
            ),
            backgroundColor: colors.surface,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppPalette.of(context);
    final editingKey = _weekdayKeys[_editingDayIndex];
    final editingTasks = _todosByDay[editingKey] ?? const <String>[];
    final sourceCount = editingTasks.length;
    final targetTitles = _copyTargets
        .map((e) => _weekdayTitles[e] ?? e.toUpperCase())
        .toList();

    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: _dismissNameEditor,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 24),
        children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Profile',
                style: TextStyle(
                  fontSize: AppTextSize.s22,
                  fontWeight: FontWeight.w800,
                  color: colors.text,
                  height: 1,
                ),
              ),
            ),
            IconButton(
              onPressed: () => _logout(context),
              icon: Icon(Icons.logout, size: 20, color: colors.muted),
              tooltip: 'Logout',
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _nameController,
                focusNode: _nameFocusNode,
                onSubmitted: (_) => _dismissNameEditor(),
                onTapOutside: (_) => _dismissNameEditor(),
                style: TextStyle(
                  fontSize: AppTextSize.s18,
                  color: colors.text,
                  fontWeight: FontWeight.w700,
                  height: 1.15,
                ),
                cursorColor: colors.accent,
                decoration: InputDecoration(
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(vertical: 6),
                  border: InputBorder.none,
                  hintText: 'Tap to set your name',
                  hintStyle: TextStyle(
                    fontSize: AppTextSize.s18,
                    color: colors.muted.withOpacity(0.5),
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ),
            IconButton(
              onPressed: () {
                if (_nameFocusNode.hasFocus) {
                  _dismissNameEditor();
                } else {
                  _nameFocusNode.requestFocus();
                }
              },
              icon: Icon(Icons.edit_outlined, size: 20, color: colors.muted),
              tooltip: 'Edit name',
            ),
          ],
        ),
        const SizedBox(height: 16),
        Text(
          'ROUTINE',
          style: TextStyle(
            fontSize: AppTextSize.s13,
            fontWeight: FontWeight.w800,
            color: colors.muted.withOpacity(0.75),
            letterSpacing: 1.2,
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 68,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: _weekdayKeys.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              final dayKey = _weekdayKeys[index];
              return _RoutineDayChip(
                label: _weekdayTitles[dayKey] ?? '?',
                count: (_todosByDay[dayKey] ?? const <String>[]).length,
                isSelected: index == _editingDayIndex,
                onTap: () {
                  _dismissNameEditor();
                  setState(() {
                    _editingDayIndex = index;
                    _editingTaskIndex = null;
                    _editingTaskDay = null;
                    _editTaskController.clear();
                    _copyTargets.remove(dayKey);
                  });
                },
              );
            },
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: colors.cardBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      "Copy ${_weekdayTitles[editingKey]}'s $sourceCount tasks to",
                      style: TextStyle(
                        fontSize: AppTextSize.s13,
                        color: colors.low,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(
                    height: 42,
                    child: FilledButton(
                      onPressed: _applyingCopy ? null : _applyCopy,
                      style: FilledButton.styleFrom(
                        backgroundColor: colors.accent,
                        foregroundColor: colors.surface,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: _applyingCopy
                          ? SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: colors.surface,
                              ),
                            )
                          : const Text(
                              'APPLY',
                              style: TextStyle(
                                fontSize: AppTextSize.s12,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _weekdayKeys.where((d) => d != editingKey).map((d) {
                  final selected = _copyTargets.contains(d);
                  return InkWell(
                    onTap: () {
                      setState(() {
                        if (selected) {
                          _copyTargets.remove(d);
                        } else {
                          _copyTargets.add(d);
                        }
                      });
                    },
                    borderRadius: BorderRadius.circular(999),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: selected
                            ? colors.accent.withOpacity(0.14)
                            : colors.inputFill,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: selected ? colors.accent : colors.cardBorder,
                        ),
                      ),
                      child: Text(
                        _weekdayTitles[d] ?? d.toUpperCase(),
                        style: TextStyle(
                          fontSize: AppTextSize.s11,
                          color: selected ? colors.accent : colors.low,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 8),
              Text(
                targetTitles.isEmpty
                    ? 'Select one or more target days, then tap APPLY.'
                    : 'Selected: ${targetTitles.join(', ')}',
                style: TextStyle(
                  fontSize: AppTextSize.s11,
                  color: colors.muted,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Container(
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: colors.cardBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${_weekdayTitles[editingKey]} (EDITING)',
                        style: TextStyle(
                          fontSize: AppTextSize.s13,
                          color: colors.muted,
                          letterSpacing: 1.1,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    Text(
                      '${editingTasks.length} tasks',
                      style: TextStyle(
                        fontSize: AppTextSize.s13,
                        color: colors.low,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              Divider(height: 1, color: colors.cardBorder),
              if (editingTasks.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 18,
                  ),
                  child: Text(
                    'No tasks for this day.',
                    style: TextStyle(
                      fontSize: AppTextSize.s13,
                      color: colors.low,
                    ),
                  ),
                )
              else
                ...editingTasks.asMap().entries.map((entry) {
                  final task = entry.value;
                  final isEditingTask =
                      _editingTaskDay == editingKey &&
                      _editingTaskIndex == entry.key;
                  return Dismissible(
                    key: ValueKey('$editingKey-$task-${entry.key}'),
                    direction: DismissDirection.endToStart,
                    onDismissed: (_) => _removeTask(entry.key),
                    background: Container(
                      alignment: Alignment.centerRight,
                      padding: const EdgeInsets.only(right: 18),
                      color: colors.deleteBg,
                      child: Icon(Icons.delete_outline, color: colors.danger),
                    ),
                    child: HabitTaskRow(
                      title: task,
                      editable: true,
                      showLeadingToggle: false,
                      isEditing: isEditingTask,
                      editController: _editTaskController,
                      onEditSubmitted: (value) =>
                          _submitTaskEdit(editingKey, entry.key, value),
                      onEditTap: () {
                        _dismissNameEditor();
                        _startEditTask(entry.key);
                      },
                    ),
                  );
                }),
              Divider(height: 1, color: colors.cardBorder),
              if (_showInlineAddTask)
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
                  child: Row(
                    children: [
                      Expanded(
                        child: SizedBox(
                          height: 24,
                          child: TextField(
                            controller: _inlineTaskController,
                            autofocus: true,
                            textInputAction: TextInputAction.done,
                            onSubmitted: (_) => _commitPendingTaskInput(),
                            onTapOutside: (_) => _commitPendingTaskInput(),
                            minLines: 1,
                            maxLines: 1,
                            textAlignVertical: TextAlignVertical.center,
                            style: TextStyle(
                              fontSize: AppTextSize.s15,
                              color: colors.text,
                            ),
                            cursorColor: colors.accent,
                            decoration: InputDecoration(
                              isDense: true,
                              border: InputBorder.none,
                              contentPadding: EdgeInsets.zero,
                              hintText: 'New task',
                              hintStyle: TextStyle(color: colors.low),
                            ),
                          ),
                        ),
                      ),
                      SizedBox(
                        width: 24,
                        height: 24,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () {
                            _inlineTaskController.clear();
                            setState(() => _showInlineAddTask = false);
                          },
                          child: Icon(
                            Icons.close,
                            color: colors.muted,
                            size: 18,
                          ),
                        ),
                      ),
                    ],
                  ),
                )
              else
                AddHabitButton(
                  enabled: true,
                  onTap: () {
                    _dismissNameEditor();
                    setState(() => _showInlineAddTask = true);
                  },
                ),
            ],
          ),
        ),
        ],
      ),
    );
  }
}

class _RoutineDayChip extends StatelessWidget {
  final String label;
  final int count;
  final bool isSelected;
  final VoidCallback onTap;

  const _RoutineDayChip({
    required this.label,
    required this.count,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppPalette.of(context);

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        width: 52,
        decoration: BoxDecoration(
          color: isSelected ? colors.accent : colors.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: isSelected ? colors.accent : colors.cardBorder,
            width: 1,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Center(
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: AppTextSize.s11,
                  color: isSelected
                      ? Colors.white.withOpacity(0.82)
                      : colors.inactive,
                ),
              ),
            ),
            const SizedBox(height: 4),
            Center(
              child: Text(
                '$count',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: AppTextSize.s18,
                  fontWeight: FontWeight.w700,
                  color: isSelected ? Colors.white : colors.text,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

