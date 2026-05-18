import 'package:flutter/material.dart';

import '../components/app_header.dart';
import '../components/bottom_nav.dart';
import '../state/app_state.dart';
import '../theme.dart';
import 'board_screen.dart';
import 'profile_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final AppState _state = AppState();
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _state.loadDayFromApi(_state.selectedDay);
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _state,
      builder: (context, _) {
        return Scaffold(
          backgroundColor: AppPalette.of(context).background,
          body: SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const AppHeader(),
                Expanded(
                  child: _tab == 0
                      ? _TrackerView(state: _state)
                      : _tab == 1
                          ? BoardScreen(state: _state)
                          : const ProfileScreen(),
                ),
              ],
            ),
          ),
          bottomNavigationBar: BottomNav(
            current: _tab,
            onTap: (i) => setState(() => _tab = i),
          ),
        );
      },
    );
  }
}

class _TrackerView extends StatefulWidget {
  final AppState state;

  const _TrackerView({required this.state});

  @override
  State<_TrackerView> createState() => _TrackerViewState();
}

class _TrackerViewState extends State<_TrackerView> {
  late final ScrollController _dayScroll;
  bool _showInlineAdd = false;
  final TextEditingController _inlineNameController = TextEditingController();
  final TextEditingController _editNameController = TextEditingController();
  String? _editingHabitId;

  @override
  void initState() {
    super.initState();
    _dayScroll = ScrollController();
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToSelected());
  }

  @override
  void dispose() {
    _dayScroll.dispose();
    _inlineNameController.dispose();
    _editNameController.dispose();
    super.dispose();
  }

  void _scrollToSelected() {
    if (!_dayScroll.hasClients) return;
    final offset = (widget.state.selectedIndex * 68.0) - 100;
    _dayScroll.animateTo(
      offset.clamp(0, _dayScroll.position.maxScrollExtent),
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOut,
    );
  }

  

  void _deleteHabit(BuildContext context, AppState state, Habit habit, int index) {
    final colors = AppPalette.of(context);
    state.removeHabit(habit.id);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.fixed,
          backgroundColor: colors.surface,
          content: Text('Task deleted', style: TextStyle(color: colors.text)),
          action: SnackBarAction(
            label: 'Undo',
            textColor: colors.accent,
            onPressed: () => state.insertHabitAt(habit, index),
          ),
        ),
      );
  }

  void _commitPendingInput() {
    bool changed = false;

    if (_editingHabitId != null) {
      final name = _editNameController.text.trim();
      if (name.isNotEmpty) {
        widget.state.updateHabit(_editingHabitId!, name, '');
      }
      _editNameController.clear();
      _editingHabitId = null;
      changed = true;
    }

    if (_showInlineAdd) {
      final name = _inlineNameController.text.trim();
      if (name.isNotEmpty) {
        widget.state.addHabit(name, '');
      }
      _inlineNameController.clear();
      _showInlineAdd = false;
      changed = true;
    }

    FocusScope.of(context).unfocus();
    if (changed) {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final colors = AppPalette.of(context);
    final selectedDay = state.selectedDay;
    final data = state.selectedDayData;
    final isEditable = state.isEditable(selectedDay);
    final dateText = _formatDate(selectedDay);
    final progress = data.totalCount == 0 ? 0.0 : data.doneCount / data.totalCount;

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: _commitPendingInput,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 6, 18, 16),
        children: [
     
        Row(
          children: [
            _StatCard(label: 'Streak', value: '${state.currentStreak}', color: const Color(0xFFF59E0B)),
            const SizedBox(width: 10),
            _StatCard(label: 'Best', value: '${state.bestStreak}', color: colors.success),
            const SizedBox(width: 10),
            _StatCard(label: 'Perfect Days', value: '${state.perfectDays}', color: colors.accent),
          ],
        ),
        const SizedBox(height: 14),
        SizedBox(
          height: 68,
          child: ListView.builder(
            controller: _dayScroll,
            scrollDirection: Axis.horizontal,
            itemCount: state.allDays.length,
            itemBuilder: (context, index) {
              final day = state.allDays[index];
              return _DayChip(
                day: day,
                isSelected: index == state.selectedIndex,
                isFuture: state.isFuture(day),
                onTap: state.isFuture(day) ? null : () => state.selectDay(index),
              );
            },
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  minHeight: 8,
                  value: progress.clamp(0.0, 1.0),
                  backgroundColor: colors.border.withOpacity(0.65),
                  valueColor: AlwaysStoppedAnimation<Color>(
                    data.totalCount > 0 && data.doneCount == data.totalCount ? colors.success : colors.accent,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 14),
            Text(
              '${data.doneCount}/${data.totalCount}',
              style: TextStyle(fontSize: 13, color: colors.low, fontWeight: FontWeight.w600),
            ),
          ],
        ),
        if (data.totalCount > 0 && data.doneCount == data.totalCount) ...[
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: colors.successSoft,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: colors.success.withOpacity(0.22)),
            ),
            child: Row(
              children: [
                Text('🏆', style: TextStyle(fontSize: 22, color: colors.success)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Perfect Day!',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: colors.text),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'You did it. See you tomorrow.',
                        style: TextStyle(fontSize: 13, color: colors.low),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 18),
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
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        state.isToday(selectedDay) ? 'TODAY' : dateText,
                        style: TextStyle(
                          fontSize: 13,
                          color: colors.inactive,
                          letterSpacing: 1.2,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Icon(
                      isEditable ? Icons.lock_open_rounded : Icons.lock_outline_rounded,
                      size: 14,
                      color: isEditable ? colors.accent : colors.muted,
                    ),
                  ],
                ),
              ),
             Divider(height: 1, color: colors.cardBorder),
              if (data.habits.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
                  child: Text(
                    'No tasks for this day.',
                    style: TextStyle(fontSize: 13, color: colors.low),
                  ),
                )
              else
                ...data.habits.asMap().entries.map((entry) {
                  final habit = entry.value;
                  final done = data.checked.contains(habit.id);
                  return Dismissible(
                    key: ValueKey(habit.id),
                    direction: isEditable ? DismissDirection.endToStart : DismissDirection.none,
                    onDismissed: (_) => _deleteHabit(context, state, habit, entry.key),
                    background: Container(
                      alignment: Alignment.centerRight,
                      padding: const EdgeInsets.only(right: 18),
                      color: colors.deleteBg,
                      child: Icon(Icons.delete_outline, color: colors.danger),
                    ),
                    child: _HabitRow(
                      habit: habit,
                      isDone: done,
                      editable: isEditable,
                      onTap: () => state.toggleHabit(habit.id),
                      isEditing: _editingHabitId == habit.id,
                      editController: _editNameController,
                      onEditSubmitted: (value) {
                        final name = value.trim();
                        if (name.isEmpty) return;
                        widget.state.updateHabit(habit.id, name, '');
                        _editNameController.clear();
                        setState(() => _editingHabitId = null);
                      },
                      onEdit: isEditable
                          ? () {
                              _editNameController.text = habit.name;
                              _editingHabitId = habit.id;
                              setState(() {
                                _showInlineAdd = false;
                              });
                            }
                          : null,
                    ),
                  );
                }),
              Divider(height: 1, color: colors.cardBorder),
              if (_showInlineAdd)
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
                  child: Row(
                    children: [
                      Container(
                        width: 24,
                        height: 24,
                        decoration: BoxDecoration(
                          color: Colors.transparent,
                          shape: BoxShape.circle,
                          border: Border.all(color: AppPalette.of(context).inactive, width: 1.0),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: SizedBox(
                          height: 24,
                          child: TextField(
                            controller: _inlineNameController,
                            autofocus: true,
                            textInputAction: TextInputAction.done,
                            onSubmitted: (_) => _commitPendingInput(),
                            onTapOutside: (_) => _commitPendingInput(),
                            minLines: 1,
                            maxLines: 1,
                            textAlignVertical: TextAlignVertical.center,
                            decoration: InputDecoration(
                              isDense: true,
                              border: InputBorder.none,
                              contentPadding: EdgeInsets.zero,
                              hintText: 'New task',
                              hintStyle: TextStyle(color: AppPalette.of(context).low),
                            ),
                            style: TextStyle(fontSize: 15, color: AppPalette.of(context).text),
                          ),
                        ),
                      ),
                      SizedBox(
                        width: 24,
                        height: 24,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () {
                            _inlineNameController.clear();
                            setState(() => _showInlineAdd = false);
                          },
                          child: Icon(Icons.close, color: AppPalette.of(context).muted, size: 18),
                        ),
                      ),
                    ],
                  ),
                )
              else
                _AddHabitButton(
                  enabled: isEditable,
                  onTap: () => setState(() {
                    _editingHabitId = null;
                    _showInlineAdd = isEditable;
                  }),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Text(
          isEditable ? 'Tap the circle to complete, and swipe left to delete.' : 'This day is view only.',
          style: TextStyle(fontSize: 11, color: colors.low),
        ),
        ],
      ),
    );
  }

  String _formatDate(DateTime d) {
    const weekdays = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
    const months = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];
    return '${weekdays[d.weekday - 1].toUpperCase()}, ${months[d.month - 1].toUpperCase()} ${d.day}';
  }
}

class _StatCard extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _StatCard({required this.label, required this.value, required this.color});

  @override
  Widget build(BuildContext context) {
    final colors = AppPalette.of(context);
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: colors.card,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: colors.cardBorder),
        ),
        child: Column(
          children: [
            SizedBox(
              height: 30,
              child: Center(
                child: Text(
                  value,
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: color,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              style: TextStyle(fontSize: 12, color: colors.muted),
            ),
          ],
        ),
      ),
    );
  }
}

class _DayChip extends StatelessWidget {
  final DateTime day;
  final bool isSelected;
  final bool isFuture;
  final VoidCallback? onTap;

  const _DayChip({
    required this.day,
    required this.isSelected,
    required this.isFuture,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppPalette.of(context);
    const labels = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final label = labels[day.weekday - 1];

    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          width: 52,
          decoration: BoxDecoration(
            color: isSelected ? colors.accent : colors.card,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: isSelected ? colors.accent : colors.cardBorder,
              width: 1,
            ),
          ),
          child: Stack(
            children: [
              SizedBox.expand(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Center(
                      child: Text(
                        label,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 11,
                          color: isSelected ? Colors.white.withOpacity(0.82) : colors.inactive,
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Center(
                      child: Text(
                        '${day.day}',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: isSelected ? Colors.white : (isFuture ? colors.dim : colors.text),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (isFuture)
                Positioned(
                  right: 6,
                  top: 6,
                  child: Icon(Icons.lock_outline, size: 10, color: colors.dim),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HabitRow extends StatelessWidget {
  final Habit habit;
  final bool isDone;
  final bool editable;
  final VoidCallback onTap;
  final VoidCallback? onEdit;
  final bool isEditing;
  final TextEditingController editController;
  final ValueChanged<String>? onEditSubmitted;

  const _HabitRow({
    required this.habit,
    required this.isDone,
    required this.editable,
    required this.onTap,
    this.onEdit,
    this.isEditing = false,
    required this.editController,
    this.onEditSubmitted,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppPalette.of(context);

    return Container(
      color: colors.surface,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                GestureDetector(
                  onTap: editable ? onTap : null,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      color: isDone ? colors.accent : Colors.transparent,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: isDone ? colors.accent : colors.inactive,
                        width: 1.4,
                      ),
                    ),
                    child: isDone ? const Icon(Icons.check, size: 14, color: Colors.white) : null,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: GestureDetector(
                    onTap: editable && onEdit != null ? onEdit : null,
                    child: SizedBox(
                      height: 24,
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: isEditing
                            ? TextField(
                                controller: editController,
                                autofocus: true,
                                textInputAction: TextInputAction.done,
                                onSubmitted: onEditSubmitted,
                                onTapOutside: (_) => onEditSubmitted?.call(editController.text),
                                minLines: 1,
                                maxLines: 1,
                                textAlignVertical: TextAlignVertical.center,
                                decoration: const InputDecoration(
                                  isDense: true,
                                  border: InputBorder.none,
                                  contentPadding: EdgeInsets.zero,
                                ),
                                style: TextStyle(fontSize: 15, color: colors.text),
                              )
                            : Text(
                                habit.name,
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w400,
                                  color: isDone ? colors.low : colors.text,
                                  decoration: isDone ? TextDecoration.lineThrough : null,
                                ),
                              ),
                      ),
                    ),
                  ),
                ),
                if (isEditing)
                  SizedBox(
                    width: 24,
                    height: 24,
                    child: Center(
                      child: Icon(Icons.edit, size: 14, color: colors.muted),
                    ),
                  ),
              ],
            ),
          ),
          Divider(color: colors.divider, height: 1),
        ],
      ),
    );
  }
}

class _AddHabitButton extends StatelessWidget {
  final bool enabled;
  final VoidCallback onTap;

  const _AddHabitButton({required this.enabled, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final colors = AppPalette.of(context);
    return InkWell(
      onTap: enabled ? onTap : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: enabled ? colors.accent : colors.cardBorder,
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.add, size: 16, color: enabled ? Colors.white : colors.inactive),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Add Habit',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                  color: enabled ? colors.low : colors.inactive,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}


