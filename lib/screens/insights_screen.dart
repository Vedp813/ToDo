import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/habit.dart';
import '../state/habit_store.dart';
import '../theme/app_theme.dart';
import '../widgets/ambient_canvas.dart';
import '../widgets/habit_charts.dart';
import '../widgets/habit_icon.dart';
import 'habit_detail_sheet.dart';

class InsightsScreen extends StatelessWidget {
  const InsightsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = HabitStoreScope.of(context);
    final palette = HabitPalette.of(context);
    final habits = store.allActiveHabits;
    final today = dateOnly(DateTime.now());

    final last7 = List.generate(7, (i) {
      final d = today.subtract(Duration(days: 6 - i));
      final done = habits.where((h) => h.isCompletedOn(d, now: today)).length;
      return (date: d, done: done);
    });

    final ranked = List<Habit>.from(habits)
      ..sort(
        (a, b) => b
            .currentStreak(now: today)
            .compareTo(a.currentStreak(now: today)),
      );

    final avgConsistency = habits.isEmpty
        ? 0.0
        : habits
                .map((h) => h.completionRate30d(now: today))
                .reduce((a, b) => a + b) /
            habits.length;

    return AmbientCanvas(
      seed: 4,
      child: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: ListView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 136),
              children: [
                Text(
                  'Insights',
                  style: TextStyle(
                    color: palette.textPrimary,
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Your consistency & quiet daily rhythm',
                  style: TextStyle(
                    color: palette.textMuted,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 16),

                // Top KPI Cards
                Row(
                  children: [
                    _StatTile(
                      label: '30d Consistency',
                      value: '${avgConsistency.round()}%',
                      icon: Icons.auto_graph_rounded,
                      color: palette.accent,
                    ),
                    const SizedBox(width: 10),
                    _StatTile(
                      label: 'Best Streak',
                      value: '${store.overallBestStreak}d',
                      icon: Icons.local_fire_department_rounded,
                      color: palette.warning,
                    ),
                    const SizedBox(width: 10),
                    _StatTile(
                      label: 'Total Wins',
                      value: '${store.totalCompletionsAllHabits}',
                      icon: Icons.check_circle_rounded,
                      color: palette.success,
                    ),
                  ],
                ),

                const SizedBox(height: 16),

                // Combined All-Habits Contribution Heatmap
                _CardSection(
                  title: 'Combined Activity Grid',
                  subtitle: 'Daily intensity across all active habits',
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final dynWeeks = constraints.maxWidth.isFinite
                          ? math.max(
                              20,
                              ((constraints.maxWidth + 3.5) / 16.0).floor(),
                            )
                          : 20;
                      return CombinedActivityHeatmap(
                        habits: habits,
                        weeks: dynWeeks,
                        weekStartDay: store.weekStartDay,
                      );
                    },
                  ),
                ),

                const SizedBox(height: 16),

                // Last 7 Days Bar Chart (count labels sit directly 4px above each bar — zero void!)
                _CardSection(
                  title: 'Last 7 Days',
                  subtitle: 'Habits completed each day',
                  child: SizedBox(
                    height: 136,
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final maxBarH =
                            (constraints.maxHeight - 48.0).clamp(24.0, 110.0);
                        final total = habits.isEmpty ? 1 : habits.length;

                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: last7.map((item) {
                            final frac = (item.done / total).clamp(0.0, 1.0);
                            final barH = item.done == 0
                                ? 8.0
                                : math.max(14.0, maxBarH * frac);
                            final isToday = item.date == today;
                            return Expanded(
                              child: Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 4),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.end,
                                  children: [
                                    Text(
                                      '${item.done}',
                                      maxLines: 1,
                                      style: TextStyle(
                                        color: item.done > 0
                                            ? palette.textPrimary
                                            : palette.textMuted,
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    AnimatedContainer(
                                      duration:
                                          const Duration(milliseconds: 240),
                                      height: barH,
                                      width: 24,
                                      decoration: BoxDecoration(
                                        color: item.done == 0
                                            ? palette.tileEmpty
                                            : isToday
                                                ? palette.accent
                                                : palette.accent
                                                    .withValues(alpha: 0.68),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      DateFormat('E')
                                          .format(item.date)
                                          .substring(0, 2),
                                      maxLines: 1,
                                      style: TextStyle(
                                        color: isToday
                                            ? palette.accent
                                            : palette.textMuted,
                                        fontSize: 11,
                                        fontWeight: isToday
                                            ? FontWeight.w800
                                            : FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          }).toList(),
                        );
                      },
                    ),
                  ),
                ),

                const SizedBox(height: 16),

                // Habit Leaderboard
                _CardSection(
                  title: 'Habit Leaderboard',
                  subtitle: 'Ranked by active streak',
                  child: ranked.isEmpty
                      ? Text(
                          'Create a habit to see your streaks and consistency here.',
                          style: TextStyle(color: palette.textMuted),
                        )
                      : Column(
                          children: ranked.map((h) {
                            final streak = h.currentStreak(now: today);
                            final rate =
                                h.completionRate30d(now: today).round();
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: GestureDetector(
                                onTap: () =>
                                    showHabitDetailSheet(context, h.id),
                                child: Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: palette.cardElevated
                                        .withValues(alpha: 0.72),
                                    borderRadius: BorderRadius.circular(15),
                                    border: Border.all(color: palette.border),
                                  ),
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 36,
                                        height: 36,
                                        decoration: BoxDecoration(
                                          color: h.color.withValues(alpha: 0.18),
                                          borderRadius:
                                              BorderRadius.circular(10),
                                        ),
                                        child: Center(
                                          child: HabitIconGlyph.forHabit(
                                            h,
                                            size: 19,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              h.name,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                color: palette.textPrimary,
                                                fontSize: 14,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                            Text(
                                              h.isQuit
                                                  ? '${h.formattedCleanTimer()} · Best ${h.bestStreak(now: today)}d'
                                                  : '$rate% in 30d · Best ${h.bestStreak(now: today)}d',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                color: palette.textMuted,
                                                fontSize: 11.5,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 5,
                                        ),
                                        decoration: BoxDecoration(
                                          color: h.color.withValues(alpha: 0.16),
                                          borderRadius:
                                              BorderRadius.circular(20),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              Icons
                                                  .local_fire_department_rounded,
                                              color: h.color,
                                              size: 14,
                                            ),
                                            const SizedBox(width: 3),
                                            Text(
                                              '${streak}d',
                                              style: TextStyle(
                                                color: h.color,
                                                fontSize: 12.5,
                                                fontWeight: FontWeight.w800,
                                              ),
                                            ),
                                          ],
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
        ),
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;

  const _StatTile({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final palette = HabitPalette.of(context);
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: palette.card,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: palette.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color, size: 20),
            const SizedBox(height: 8),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                value,
                style: TextStyle(
                  color: palette.textPrimary,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            Text(
              label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: palette.textMuted, fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }
}

class _CardSection extends StatelessWidget {
  final String title;
  final String subtitle;
  final Widget child;

  const _CardSection({
    required this.title,
    required this.subtitle,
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
          Text(
            title,
            style: TextStyle(
              color: palette.textPrimary,
              fontSize: 15.5,
              fontWeight: FontWeight.w700,
            ),
          ),
          Text(
            subtitle,
            style: TextStyle(color: palette.textMuted, fontSize: 12),
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}
