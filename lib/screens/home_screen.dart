import 'package:flutter/material.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../components/bottom_nav.dart';
import 'board_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final AppState _state = AppState();
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _state,
      builder: (context, _) {
        return Scaffold(
          backgroundColor: AppColors.background,
            body: _tab == 0
              ? _TrackerView(state: _state)
              : BoardScreen(state: _state),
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

  @override
  void initState() {
    super.initState();
    _dayScroll = ScrollController();
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToSelected());
  }

  void _scrollToSelected() {
    final offset = (widget.state.selectedIndex * 72.0) - 100;
    _dayScroll.animateTo(
      offset.clamp(0, _dayScroll.position.maxScrollExtent),
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOut,
    );
  }

  @override
  void dispose() {
    _dayScroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final data = state.selectedDayData;
    final editable = state.isEditable(state.selectedDay);
    final dayName = _dayLabel(state.selectedDay);

    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  dayName.toUpperCase(),
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.muted,
                    letterSpacing: 1.2,
                    fontWeight: FontWeight.w400,
                  ),
                ),
                const SizedBox(height: 2),
                const Text(
                  'discipline',
                  style: TextStyle(
                    fontSize: 36,
                    fontWeight: FontWeight.w700,
                    color: AppColors.text,
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: 20),

                // Stats row
                Row(
                  children: [
                        _StatCard(label: 'Streak', value: '${state.currentStreak}', color: const Color(0xFFEF9F27)),
                    const SizedBox(width: 10),
                    _StatCard(label: 'Best', value: '${state.bestStreak}', color: const Color(0xFF4CAF7D)),
                    const SizedBox(width: 10),
                    _StatCard(label: 'Perfect Days', value: '${state.perfectDays}', color: AppColors.accent),
                  ],
                ),
                const SizedBox(height: 20),
              ],
            ),
          ),

          // Day strip
          SizedBox(
            height: 80,
            child: ListView.builder(
              controller: _dayScroll,
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              itemCount: state.allDays.length,
              itemBuilder: (ctx, i) {
                final day = state.allDays[i];
                final isSelected = i == state.selectedIndex;
                final isFuture = state.isFuture(day);
                // Allow selecting any non-future day (view-only for older days).
                final selectable = !state.isFuture(day);
                final isEditableDay = state.isEditable(day);
                return _DayChip(
                  day: day,
                  isSelected: isSelected,
                  isFuture: isFuture,
                  isEditable: isEditableDay,
                  onTap: selectable ? () { state.selectDay(i); } : null,
                );
              },
            ),
          ),
          const SizedBox(height: 16),

          // Today label + count
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  state.isToday(state.selectedDay) ? 'TODAY' : dayName.toUpperCase(),
                  style: TextStyle(
                    fontSize: 11,
                    color: AppColors.muted,
                    letterSpacing: 1.1,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                Text(
                  '${data.doneCount}/${data.totalCount} done',
                  style: const TextStyle(
                    fontSize: 13,
                    color: Color(0xFF4CAF7D),
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),

          // Divider
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Divider(color: AppColors.divider, height: 1),
          ),

          if (!editable && !state.isFuture(state.selectedDay))
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 8),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: AppColors.inputFill,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Row(
                      children: const [
                        Icon(Icons.lock, size: 14, color: AppColors.muted),
                        SizedBox(width: 8),
                        Text('View only', style: TextStyle(fontSize: 12, color: AppColors.text)),
                      ],
                    ),
                  ),
                ],
              ),
            ),

          // Task list + Add button
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
              children: [
                ...List.generate(data.habits.length, (index) {
                  final habit = data.habits[index];
                  final habitIsDone = data.checked.contains(habit.id);
                  if (editable) {
                    return Dismissible(
                      key: ValueKey(habit.id),
                      direction: DismissDirection.endToStart,
                        background: Container(
                        alignment: Alignment.centerRight,
                        padding: const EdgeInsets.only(right: 20),
                        decoration: BoxDecoration(
                          color: AppColors.deleteBg,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Icon(Icons.delete, color: AppColors.danger),
                      ),
                        onDismissed: (_) {
                        // remove and show undo snackbar
                        final removed = habit;
                        final removedIndex = index;
                        state.removeHabit(removed.id);
                        ScaffoldMessenger.of(context).hideCurrentSnackBar();
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            behavior: SnackBarBehavior.floating,
                            margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            backgroundColor: AppColors.surface,
                            content: const Text('Task removed', style: TextStyle(color: AppColors.text)),
                            action: SnackBarAction(
                              textColor: AppColors.accent,
                              label: 'Undo',
                              onPressed: () {
                                // restore
                                state.selectedDayData.habits.insert(removedIndex, removed);
                                state.notifyListeners();
                              },
                            ),
                          ),
                        );
                      },
                      child: _HabitRow(
                        habit: habit,
                        isDone: habitIsDone,
                        editable: editable,
                        onTap: () => state.toggleHabit(habit.id),
                        onDelete: null, // delete handled by swipe
                      ),
                    );
                  } else {
                    return _HabitRow(
                      habit: habit,
                      isDone: habitIsDone,
                      editable: editable,
                      onTap: () => state.toggleHabit(habit.id),
                      onDelete: null,
                    );
                  }
                }),
                const SizedBox(height: 12),
                if (editable)
                  _AddHabitButton(
                    onAdd: (name, sub) => state.addHabit(name, sub),
                  ),
                // For non-editable days: show tasks (disabled) if present,
                // otherwise show a friendly empty-state message.
                if (!editable && data.habits.isEmpty)
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 40),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.inbox, size: 48, color: AppColors.muted),
                          const SizedBox(height: 12),
                          Text(
                            'No tasks added',
                            style: TextStyle(fontSize: 18, color: AppColors.text, fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            state.isFuture(state.selectedDay)
                                ? 'This is a future day and has no tasks.'
                                : 'You didn\'t add any tasks on ${_dayLabel(state.selectedDay)} ${state.selectedDay.day}.',
                            style: TextStyle(color: AppColors.low),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _dayLabel(DateTime d) {
    const days = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
    return days[d.weekday - 1];
  }
}

class _StatCard extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _StatCard({required this.label, required this.value, required this.color});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: const TextStyle(
                fontSize: 11,
                color: AppColors.muted,
                letterSpacing: 0.3,
              ),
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
  final bool isEditable;
  final VoidCallback? onTap;

  const _DayChip({
    required this.day,
    required this.isSelected,
    required this.isFuture,
    required this.isEditable,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    const dayAbbr = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final abbr = dayAbbr[day.weekday - 1];
    final num = day.day;

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        width: 60,
        margin: const EdgeInsets.only(right: 8),
        child: Stack(
          children: [
            Container(
              decoration: BoxDecoration(
                color: isSelected
                    ? AppColors.accent
                    : isFuture
                        ? AppColors.future
                        : AppColors.surface,
                borderRadius: BorderRadius.circular(16),
              ),
              width: 60,
              height: 60,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    abbr,
                    style: TextStyle(
                      fontSize: 12,
                        color: isSelected
                          ? Colors.white.withOpacity(0.8)
                          : isFuture
                            ? AppColors.dim
                            : AppColors.muted,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '$num',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                        color: isSelected
                          ? Colors.white
                          : isFuture
                            ? AppColors.dim
                            : AppColors.text,
                    ),
                  ),
                ],
              ),
            ),
            if (!isEditable && !isFuture)
              Positioned(
                right: 4,
                top: 4,
                child: Icon(Icons.lock, size: 12, color: AppColors.muted),
              ),
          ],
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
  final VoidCallback? onDelete;

  const _HabitRow({
    required this.habit,
    required this.isDone,
    required this.editable,
    required this.onTap,
    this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        GestureDetector(
          onTap: editable ? onTap : null,
          child: Semantics(
            label: 'Habit ${habit.name}',
            toggled: isDone,
            button: editable,
            child: Opacity(
              opacity: editable ? 1.0 : 0.78,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 14),
                child: Row(
                  children: [
                    if (editable && onDelete != null)
                      GestureDetector(
                        onTap: onDelete,
                        child: Container(
                          width: 22,
                          height: 22,
                          margin: const EdgeInsets.only(right: 12),
                          decoration: BoxDecoration(
                            color: AppColors.deleteBg,
                            borderRadius: BorderRadius.circular(11),
                          ),
                          child: const Icon(
                            Icons.close,
                            size: 13,
                            color: AppColors.danger,
                          ),
                        ),
                      ),
                    // Checkbox
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: isDone ? AppColors.accent : Colors.transparent,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: isDone ? AppColors.accent : AppColors.border,
                          width: 1.5,
                        ),
                      ),
                      child: isDone
                          ? const Icon(Icons.check, size: 16, color: Colors.white)
                          : null,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            habit.name,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w400,
                              color: isDone
                                  ? AppColors.low
                                  : editable
                                      ? AppColors.text
                                      : AppColors.inactive,
                              decoration: isDone ? TextDecoration.lineThrough : null,
                              decorationColor: AppColors.accent,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            habit.subtitle,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.inactive,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        Divider(color: AppColors.divider, height: 1),
      ],
    );
  }
}

class _AddHabitButton extends StatelessWidget {
  final void Function(String name, String subtitle) onAdd;

  const _AddHabitButton({required this.onAdd});

  void _showSheet(BuildContext context) {
    final nameCtrl = TextEditingController();
    final subCtrl = TextEditingController();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(
          left: 24, right: 24, top: 24,
          bottom: MediaQuery.of(ctx).viewInsets.bottom + 32,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'new habit',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w600,
                color: AppColors.text,
              ),
            ),
            const SizedBox(height: 20),
            _SheetField(controller: nameCtrl, hint: 'habit name', autofocus: true),
            const SizedBox(height: 12),
            _SheetField(controller: subCtrl, hint: 'subtitle (e.g. 10 mins)'),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              height: 54,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.accent,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  elevation: 0,
                ),
                onPressed: () {
                  final name = nameCtrl.text.trim();
                  if (name.isNotEmpty) {
                    onAdd(name, subCtrl.text.trim().isEmpty ? '' : subCtrl.text.trim());
                    Navigator.pop(ctx);
                  }
                },
                child: const Text(
                  'Add Habit',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => _showSheet(context),
      child: CustomPaint(
        painter: _DashedRectPainter(color: AppColors.accent),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 16),
          alignment: Alignment.center,
          child: Text(
            '+ add habit',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w500,
              color: AppColors.accent,
              letterSpacing: 0.2,
            ),
          ),
        ),
      ),
    );
  }
}

class _DashedRectPainter extends CustomPainter {
  final Color color;
  final double strokeWidth;

  _DashedRectPainter({required this.color, this.strokeWidth = 1.4});

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTWH(0, 0, size.width, size.height);
    final rrect = RRect.fromRectAndRadius(rect.deflate(strokeWidth / 2), const Radius.circular(18));
    final path = Path()..addRRect(rrect);
    final paint = Paint()
      ..color = color.withOpacity(0.9)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    // draw dashed path
    for (final pm in path.computeMetrics()) {
      double distance = 0.0;
      const dash = 10.0;
      const gap = 8.0;
      while (distance < pm.length) {
        final len = (distance + dash) < pm.length ? dash : (pm.length - distance);
        final extract = pm.extractPath(distance, distance + len);
        canvas.drawPath(extract, paint);
        distance += dash + gap;
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _SheetField extends StatelessWidget {
  final TextEditingController controller;
  final String hint;
  final bool autofocus;

  const _SheetField({
    required this.controller,
    required this.hint,
    this.autofocus = false,
  });

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      autofocus: autofocus,
      style: const TextStyle(color: AppColors.text, fontSize: 15),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(color: AppColors.low),
        filled: true,
        fillColor: AppColors.inputFill,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.border, width: 1),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.border, width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: AppColors.accent, width: 1.5),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      ),
    );
  }
}
