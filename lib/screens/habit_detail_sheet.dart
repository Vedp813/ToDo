import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../models/habit.dart';
import '../state/habit_store.dart';
import '../theme/app_theme.dart';
import '../widgets/habit_charts.dart';
import '../widgets/habit_heatmap_grid.dart';
import '../widgets/habit_icon.dart';
import '../widgets/quick_log_sheet.dart';
import '../widgets/share_milestone_sheet.dart';
import '../widgets/urge_rescue_sheet.dart';
import 'habit_editor_sheet.dart';

Future<void> showHabitDetailSheet(BuildContext context, String habitId) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    useSafeArea: true,
    constraints: const BoxConstraints(maxWidth: 560),
    builder: (_) => _HabitDetailSheet(habitId: habitId),
  );
}

class _HabitDetailSheet extends StatefulWidget {
  final String habitId;

  const _HabitDetailSheet({required this.habitId});

  @override
  State<_HabitDetailSheet> createState() => _HabitDetailSheetState();
}

class _HabitDetailSheetState extends State<_HabitDetailSheet> {
  late DateTime _calendarMonth;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _calendarMonth = DateTime(now.year, now.month, 1);
  }

  void _shiftMonth(int delta) {
    setState(() {
      _calendarMonth = DateTime(_calendarMonth.year, _calendarMonth.month + delta, 1);
    });
  }

  Future<void> _confirmDelete(Habit habit) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Habit?'),
        content: Text('Delete "${habit.name}" and its check-in history?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      await HabitStoreScope.of(context).deleteHabit(habit.id);
      if (mounted) Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = HabitStoreScope.of(context);
    final habit = store.byId(widget.habitId);
    final palette = HabitPalette.of(context);

    if (habit == null) {
      return const SizedBox(height: 200, child: Center(child: Text('Habit not found')));
    }

    final accent = habit.color;
    final streak = habit.currentStreak();
    final best = habit.bestStreak();
    final total = habit.totalCompletions();
    final rate = habit.completionRate30d().toStringAsFixed(0);
    final notesEntries = habit.entries.values
        .where((e) => e.note != null && e.note!.trim().isNotEmpty)
        .toList()
      ..sort((a, b) => b.date.compareTo(a.date));

    return DraggableScrollableSheet(
      initialChildSize: 0.92,
      minChildSize: 0.6,
      maxChildSize: 0.96,
      expand: false,
      builder: (context, scrollCtrl) {
        return Container(
          decoration: BoxDecoration(
            color: palette.bgMiddle,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            border: Border.all(color: palette.border),
          ),
          child: Column(
          children: [
            // Drag handle + Header
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 12, 10),
              child: Column(
                children: [
                  Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: palette.border,
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Center(
                          child: HabitIconGlyph.forHabit(habit, size: 23),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              habit.name,
                              style: TextStyle(
                                color: palette.textPrimary,
                                fontSize: 19,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              habit.isQuit
                                  ? '${habit.formattedCleanTimer()} · ${habit.description.isNotEmpty ? habit.description : "Abstinence"}'
                                  : (habit.description.isNotEmpty
                                      ? habit.description
                                      : habit.formattedGoalSummary()),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: palette.textSecondary, fontSize: 12.5),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Share Milestone',
                        onPressed: () => showShareMilestoneSheet(context, habit),
                        icon: Icon(Icons.ios_share_rounded, color: accent),
                      ),
                      IconButton(
                        tooltip: 'Edit Habit',
                        onPressed: () => showHabitEditorSheet(context, existing: habit),
                        icon: Icon(Icons.edit_rounded, color: palette.textSecondary),
                      ),
                      PopupMenuButton<String>(
                        iconColor: palette.textSecondary,
                        onSelected: (action) async {
                          if (action == 'pause') {
                            final paused = habit.isPausedOn(DateTime.now());
                            await store.setHabitRestMode(
                              habit.id,
                              days: paused ? 0 : 3,
                            );
                          } else if (action == 'archive') {
                            await store.toggleArchive(habit.id);
                            if (context.mounted) Navigator.of(context).pop();
                          } else if (action == 'delete') {
                            await _confirmDelete(habit);
                          }
                        },
                        itemBuilder: (_) {
                          final paused = habit.isPausedOn(DateTime.now());
                          return [
                            PopupMenuItem(
                              value: 'pause',
                              child: Text(
                                paused
                                    ? 'Resume Habit'
                                    : 'Pause 3 Days (Rest Mode)',
                              ),
                            ),
                            PopupMenuItem(
                              value: 'archive',
                              child: Text(
                                habit.isArchived
                                    ? 'Unarchive Habit'
                                    : 'Archive Habit',
                              ),
                            ),
                            const PopupMenuItem(
                              value: 'delete',
                              child: Text(
                                'Delete Habit',
                                style: TextStyle(color: Colors.redAccent),
                              ),
                            ),
                          ];
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: ListView(
                controller: scrollCtrl,
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 36),
                children: [
                  // KPI Stat Row
                  Row(
                    children: [
                      _MetricBox(
                        label: habit.isQuit ? 'Clean Streak' : 'Streak',
                        value: '${streak}d',
                        color: accent,
                      ),
                      const SizedBox(width: 8),
                      _MetricBox(
                        label: 'Best',
                        value: '${best}d',
                        color: palette.warning,
                      ),
                      const SizedBox(width: 8),
                      _MetricBox(
                        label: 'Total',
                        value: '$total',
                        color: palette.success,
                      ),
                      const SizedBox(width: 8),
                      _MetricBox(
                        label: '30d Rate',
                        value: '$rate%',
                        color: palette.accent,
                      ),
                    ],
                  ),

                  const SizedBox(height: 12),

                  // Compassionate Shields / Rest Mode OR Quit Urge-Rescue Strip
                  if (habit.isQuit)
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              side: BorderSide(color: accent.withValues(alpha: 0.55)),
                              minimumSize: const Size(48, 46),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            onPressed: () => showUrgeRescueSheet(context, habit),
                            icon: Icon(Icons.bolt_rounded, color: accent, size: 18),
                            label: Text(
                              '60s Urge Rescue',
                              style: TextStyle(
                                color: accent,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: accent,
                              foregroundColor: Colors.white,
                              minimumSize: const Size(48, 46),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            onPressed: () => showQuickLogSheet(
                              context: context,
                              habit: habit,
                              date: DateTime.now(),
                            ),
                            icon: const Icon(Icons.shield_outlined, size: 18),
                            label: const Text(
                              'Log Clean / Slip',
                              style: TextStyle(fontWeight: FontWeight.w800),
                            ),
                          ),
                        ),
                      ],
                    )
                  else
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: palette.card,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: palette.border),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.shield_rounded,
                            size: 18,
                            color: Color(0xFF38BDF8),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '${habit.streakShields}/3 Streak Shields · +1 every 7d',
                              style: TextStyle(
                                color: palette.textSecondary,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: () {
                              final paused = habit.isPausedOn(DateTime.now());
                              store.setHabitRestMode(
                                habit.id,
                                days: paused ? 0 : 3,
                              );
                            },
                            child: Text(
                              habit.isPausedOn(DateTime.now())
                                  ? 'Resume'
                                  : 'Rest 3d',
                              style: TextStyle(
                                color: accent,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                  const SizedBox(height: 16),

                  // Interactive Full-Year Grid
                  _DetailCard(
                    title: 'Contribution Grid',
                    trailing: Text(
                      'Tap any tile to log',
                      style: TextStyle(color: palette.textMuted, fontSize: 11.5),
                    ),
                    child: HabitHeatmapGrid(
                      habit: habit,
                      weeks: 36,
                      tileSize: 13.0,
                      spacing: 3.4,
                      showMonthLabels: true,
                      weekStartDay: store.weekStartDay,
                      onDayTap: (day) {
                        HapticFeedback.lightImpact();
                        showQuickLogSheet(context: context, habit: habit, date: day);
                      },
                    ),
                  ),

                  const SizedBox(height: 16),

                  // Full Interactive Monthly Calendar Editor
                  _DetailCard(
                    title: DateFormat('MMMM yyyy').format(_calendarMonth),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          onPressed: () => _shiftMonth(-1),
                          icon: const Icon(Icons.chevron_left_rounded),
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          onPressed: () => _shiftMonth(1),
                          icon: const Icon(Icons.chevron_right_rounded),
                        ),
                      ],
                    ),
                    child: _MonthlyCalendarEditor(
                      habit: habit,
                      month: _calendarMonth,
                      weekStartDay: store.weekStartDay,
                      onTapDay: (day) {
                        HapticFeedback.lightImpact();
                        showQuickLogSheet(context: context, habit: habit, date: day);
                      },
                    ),
                  ),

                  const SizedBox(height: 16),

                  // Last 8 Weeks Bar Chart
                  _DetailCard(
                    title: 'Weekly Completions (8 Weeks)',
                    child: WeeklyCompletionsChart(
                      weeklyCounts: habit.weeklyCompletions(),
                      accent: accent,
                    ),
                  ),

                  const SizedBox(height: 16),

                  // Weekday Consistency Breakdown
                  _DetailCard(
                    title: 'Strongest Days of Week',
                    child: WeekdayBreakdownChart(
                      counts: habit.weekdayBreakdown(),
                      accent: accent,
                    ),
                  ),

                  const SizedBox(height: 16),

                  // Recent Notes Journal
                  _DetailCard(
                    title: 'Journal Notes',
                    trailing: Text(
                      '${notesEntries.length}',
                      style: TextStyle(color: palette.textMuted, fontSize: 12),
                    ),
                    child: notesEntries.isEmpty
                        ? Text(
                            'No notes yet. Tap any calendar day to jot down wins, reflections, or triggers.',
                            style: TextStyle(color: palette.textMuted, fontSize: 13),
                          )
                        : Column(
                            children: notesEntries.take(8).map((entry) {
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: GestureDetector(
                                  onTap: () => showQuickLogSheet(
                                    context: context,
                                    habit: habit,
                                    date: parseDateKey(entry.date),
                                  ),
                                  child: Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: palette.cardElevated,
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          DateFormat('EEE, MMM d, yyyy')
                                              .format(parseDateKey(entry.date)),
                                          style: TextStyle(
                                            color: accent,
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          entry.note!,
                                          style: TextStyle(
                                            color: palette.textPrimary,
                                            fontSize: 13.5,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                  ),
                ],
              ),
            ),
          ],
          ),
        );
      },
    );
  }
}

class _MetricBox extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _MetricBox({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final palette = HabitPalette.of(context);
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
        decoration: BoxDecoration(
          color: palette.card,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: palette.border),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: TextStyle(
                color: color,
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: palette.textMuted,
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DetailCard extends StatelessWidget {
  final String title;
  final Widget? trailing;
  final Widget child;

  const _DetailCard({
    required this.title,
    this.trailing,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final palette = HabitPalette.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: palette.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    color: palette.textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              ?trailing,
            ],
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

class _MonthlyCalendarEditor extends StatelessWidget {
  final Habit habit;
  final DateTime month;
  final int weekStartDay;
  final ValueChanged<DateTime> onTapDay;

  const _MonthlyCalendarEditor({
    required this.habit,
    required this.month,
    this.weekStartDay = 1,
    required this.onTapDay,
  });

  @override
  Widget build(BuildContext context) {
    final palette = HabitPalette.of(context);
    final accent = habit.color;
    final today = dateOnly(DateTime.now());
    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
    final firstWeekday = DateTime(month.year, month.month, 1).weekday;
    final leadingBlanks =
        weekStartDay == 7 ? (firstWeekday % 7) : (firstWeekday - 1);
    final headers = weekStartDay == 7
        ? const ['S', 'M', 'T', 'W', 'T', 'F', 'S']
        : const ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

    return Column(
      children: [
        Row(
          children: headers
              .map(
                (h) => Expanded(
                  child: Center(
                    child: Text(
                      h,
                      style: TextStyle(
                        color: palette.textMuted,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              )
              .toList(),
        ),
        const SizedBox(height: 8),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: leadingBlanks + daysInMonth,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 7,
            mainAxisSpacing: 6,
            crossAxisSpacing: 6,
          ),
          itemBuilder: (context, idx) {
            if (idx < leadingBlanks) return const SizedBox.shrink();
            final dayNum = idx - leadingBlanks + 1;
            final d = DateTime(month.year, month.month, dayNum);
            final isFuture = d.isAfter(today);
            final isToday = d == today;
            final progress = habit.progressForDate(d, now: today);
            final entry = habit.entryForDate(d);
            final hasNote = entry?.note != null && entry!.note!.trim().isNotEmpty;

            Color bg;
            if (isFuture) {
              bg = palette.tileEmpty.withValues(alpha: 0.3);
            } else if (habit.isShieldedOn(d)) {
              bg = const Color(0xFF38BDF8).withValues(alpha: 0.32);
            } else if (habit.isPausedOn(d) && progress <= 0) {
              bg = palette.textMuted.withValues(alpha: 0.18);
            } else if (progress <= -0.9) {
              bg = palette.danger.withValues(alpha: 0.28);
            } else if (progress >= 1.0) {
              bg = accent;
            } else if (progress > 0) {
              bg = accent.withValues(alpha: 0.3 + progress * 0.5);
            } else {
              bg = palette.tileEmpty;
            }

            return GestureDetector(
              onTap: isFuture ? null : () => onTapDay(d),
              child: Container(
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: BorderRadius.circular(10),
                  border: isToday
                      ? Border.all(color: palette.textPrimary, width: 1.5)
                      : null,
                ),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Text(
                      '$dayNum',
                      style: TextStyle(
                        color: isFuture
                            ? palette.textMuted.withValues(alpha: 0.4)
                            : progress >= 1.0
                                ? Colors.white
                                : palette.textPrimary,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (hasNote)
                      Positioned(
                        bottom: 4,
                        child: Container(
                          width: 4,
                          height: 4,
                          decoration: BoxDecoration(
                            color: progress >= 1.0 ? Colors.white : accent,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}
