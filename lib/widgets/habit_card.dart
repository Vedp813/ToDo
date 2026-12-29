import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/habit.dart';
import '../theme/app_theme.dart';
import 'habit_heatmap_grid.dart';
import 'habit_icon.dart';

/// Spacious HabitKit-inspired habit card with:
/// - Semantic >=48x48dp 1-tap check-in button
/// - Dedicated Quit-Habit Live Elapsed Clean Timer (`14d 06h 22m clean`) + `⚡ Urge?` rescue pill
/// - Edge-to-edge dynamic contribution grid
class ClassicHabitCard extends StatelessWidget {
  final Habit habit;
  final int weekStartDay;
  final VoidCallback onTapCard;
  final VoidCallback? onLongPressCard;
  final VoidCallback onQuickAction;
  final VoidCallback onOpenQuickLog;
  final VoidCallback? onOpenUrgeRescue;

  const ClassicHabitCard({
    super.key,
    required this.habit,
    required this.weekStartDay,
    required this.onTapCard,
    this.onLongPressCard,
    required this.onQuickAction,
    required this.onOpenQuickLog,
    this.onOpenUrgeRescue,
  });

  @override
  Widget build(BuildContext context) {
    final palette = HabitPalette.of(context);
    final accent = habit.color;
    final today = dateOnly(DateTime.now());
    final todayProgress = habit.progressForDate(today, now: today);
    final isDoneToday = todayProgress >= 1.0;
    final isSlippedToday = habit.isSlippedOn(today, now: today);
    final streak = habit.currentStreak(now: today);
    final todayVal = habit.valueForDate(today);

    return GestureDetector(
      onTap: onTapCard,
      onLongPress: onLongPressCard,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: palette.card,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: isDoneToday
                ? accent.withValues(alpha: 0.48)
                : palette.border,
            width: isDoneToday ? 1.2 : 1.0,
          ),
          boxShadow: [
            BoxShadow(
              color: isDoneToday
                  ? accent.withValues(alpha: 0.10)
                  : Colors.black.withValues(
                      alpha: palette.isDark ? 0.18 : 0.04,
                    ),
              blurRadius: 20,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Center(
                    child: HabitIconGlyph.forHabit(habit, size: 22),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              habit.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: palette.textPrimary,
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.25,
                              ),
                            ),
                          ),
                          if (habit.isQuit) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: accent.withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                'QUIT',
                                style: TextStyle(
                                  color: accent,
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.5,
                                ),
                              ),
                            ),
                          ],
                          if (habit.streakShields > 0 && !habit.isQuit) ...[
                            const SizedBox(width: 6),
                            Icon(
                              Icons.shield_rounded,
                              size: 13,
                              color: const Color(0xFF38BDF8)
                                  .withValues(alpha: 0.9),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 3),
                      if (habit.isQuit)
                        _LiveQuitStatusRow(
                          habit: habit,
                          accent: accent,
                          palette: palette,
                          isVerifiedCleanToday: isDoneToday,
                          isSlippedToday: isSlippedToday,
                        )
                      else
                        Row(
                          children: [
                            if (streak > 0) ...[
                              Icon(
                                Icons.local_fire_department_rounded,
                                size: 13.5,
                                color: accent,
                              ),
                              const SizedBox(width: 2),
                              Text(
                                '${streak}d',
                                style: TextStyle(
                                  color: accent,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              Text(
                                ' · ',
                                style: TextStyle(
                                  color: palette.textMuted,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                            Expanded(
                              child: Text(
                                _subtitleText(
                                    todayVal, isDoneToday, isSlippedToday),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: isDoneToday
                                      ? accent
                                      : palette.textMuted,
                                  fontSize: 12.5,
                                  fontWeight: isDoneToday
                                      ? FontWeight.w600
                                      : FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
                if (habit.isQuit && onOpenUrgeRescue != null) ...[
                  const SizedBox(width: 6),
                  Semantics(
                    button: true,
                    label: 'Having an urge for ${habit.name}? Open 60 second rescue',
                    child: Tooltip(
                      message: 'Urge Rescue',
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () {
                          HapticFeedback.lightImpact();
                          onOpenUrgeRescue!();
                        },
                        child: ConstrainedBox(
                          constraints:
                              const BoxConstraints(minWidth: 48, minHeight: 48),
                          child: Center(
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: palette.warning.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color:
                                      palette.warning.withValues(alpha: 0.45),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.bolt_rounded,
                                    size: 15,
                                    color: palette.warning,
                                  ),
                                  const SizedBox(width: 2),
                                  Text(
                                    'Urge?',
                                    style: TextStyle(
                                      color: palette.warning,
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
                const SizedBox(width: 6),
                _HabitActionButton(
                  habit: habit,
                  todayValue: todayVal,
                  progress: todayProgress,
                  size: 48,
                  onTap: () {
                    if (habit.trackingType == TrackingType.measurement ||
                        habit.isQuit) {
                      HapticFeedback.lightImpact();
                      onOpenQuickLog();
                    } else {
                      onQuickAction();
                    }
                  },
                  onLongPress: () {
                    HapticFeedback.mediumImpact();
                    onOpenQuickLog();
                  },
                ),
              ],
            ),
            const SizedBox(height: 14),
            LayoutBuilder(
              builder: (context, constraints) {
                const tileSize = 12.6;
                const spacing = 3.4;
                final dynamicWeeks = constraints.maxWidth.isFinite
                    ? math.max(
                        20,
                        ((constraints.maxWidth + spacing) /
                                (tileSize + spacing))
                            .floor(),
                      )
                    : 20;
                return HabitHeatmapGrid(
                  habit: habit,
                  weeks: dynamicWeeks,
                  tileSize: tileSize,
                  spacing: spacing,
                  borderRadius: 4.0,
                  weekStartDay: weekStartDay,
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  String _subtitleText(
      double todayVal, bool isDoneToday, bool isSlippedToday) {
    if (habit.isPausedOn(DateTime.now()) && !isDoneToday) {
      return 'Rest mode · Streak protected';
    }
    if (habit.trackingType == TrackingType.count ||
        habit.trackingType == TrackingType.measurement) {
      final cur = habit.formattedValue(todayVal);
      final target = habit.formattedValue(habit.targetValue);
      final unit = habit.unit.isEmpty ? '' : ' ${habit.unit}';
      return '$cur / $target$unit';
    }
    if (isDoneToday) return 'Completed today';
    return habit.description.isNotEmpty
        ? habit.description
        : habit.formattedGoalSummary();
  }
}

/// Lightweight 30-second refreshing clean-time display (`14d 06h 22m clean`).
class _LiveQuitStatusRow extends StatefulWidget {
  final Habit habit;
  final Color accent;
  final HabitPalette palette;
  final bool isVerifiedCleanToday;
  final bool isSlippedToday;

  const _LiveQuitStatusRow({
    required this.habit,
    required this.accent,
    required this.palette,
    required this.isVerifiedCleanToday,
    required this.isSlippedToday,
  });

  @override
  State<_LiveQuitStatusRow> createState() => _LiveQuitStatusRowState();
}

class _LiveQuitStatusRowState extends State<_LiveQuitStatusRow> {
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.isSlippedToday) {
      return Text(
        'Slip logged today · Tap shield to edit',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: widget.palette.danger,
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
        ),
      );
    }

    final timerText = widget.habit.formattedCleanTimer();
    final stateLabel =
        widget.isVerifiedCleanToday ? 'Verified clean' : 'Clean so far';

    return Text(
      '$timerText · $stateLabel',
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        color: widget.isVerifiedCleanToday
            ? widget.accent
            : widget.palette.textSecondary,
        fontSize: 12.3,
        fontWeight: FontWeight.w600,
      ),
    );
  }
}

/// 2-column Bento Compact Card with full count/measurement progress parity (`1/8 · 0d streak`).
class CompactHabitCard extends StatelessWidget {
  final Habit habit;
  final int weekStartDay;
  final VoidCallback onTapCard;
  final VoidCallback? onLongPressCard;
  final VoidCallback onQuickAction;
  final VoidCallback onOpenQuickLog;

  const CompactHabitCard({
    super.key,
    required this.habit,
    required this.weekStartDay,
    required this.onTapCard,
    this.onLongPressCard,
    required this.onQuickAction,
    required this.onOpenQuickLog,
  });

  @override
  Widget build(BuildContext context) {
    final palette = HabitPalette.of(context);
    final accent = habit.color;
    final today = dateOnly(DateTime.now());
    final progress = habit.progressForDate(today, now: today);
    final isDone = progress >= 1.0;
    final todayVal = habit.valueForDate(today);

    return GestureDetector(
      onTap: onTapCard,
      onLongPress: onLongPressCard,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: palette.card,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isDone ? accent.withValues(alpha: 0.45) : palette.border,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Center(
                    child: HabitIconGlyph.forHabit(habit, size: 18),
                  ),
                ),
                const Spacer(),
                _HabitActionButton(
                  habit: habit,
                  todayValue: todayVal,
                  progress: progress,
                  size: 38,
                  minHitTarget: 48,
                  onTap: () {
                    if (habit.trackingType == TrackingType.measurement ||
                        habit.isQuit) {
                      HapticFeedback.lightImpact();
                      onOpenQuickLog();
                    } else {
                      onQuickAction();
                    }
                  },
                  onLongPress: () {
                    HapticFeedback.mediumImpact();
                    onOpenQuickLog();
                  },
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              habit.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: palette.textPrimary,
                fontSize: 14.2,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 2),
            Row(
              children: [
                Icon(
                  Icons.local_fire_department_rounded,
                  size: 12.5,
                  color: accent,
                ),
                const SizedBox(width: 3),
                Expanded(
                  child: Text(
                    habit.formattedTodayProgressSummary(
                      now: today,
                      ultraCompact: true,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: isDone ? accent : palette.textSecondary,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const Spacer(),
            HabitHeatmapGrid(
              habit: habit,
              weeks: 11,
              tileSize: 8.5,
              spacing: 2.3,
              borderRadius: 2.5,
              weekStartDay: weekStartDay,
              scrollable: true,
            ),
          ],
        ),
      ),
    );
  }
}

/// 7-day circular rhythm card with full count/measurement progress parity (`1 / 8 glasses`).
class WeeklyHabitCard extends StatelessWidget {
  final Habit habit;
  final VoidCallback onTapCard;
  final VoidCallback? onLongPressCard;
  final ValueChanged<DateTime> onToggleDay;
  final ValueChanged<DateTime> onOpenDayLog;

  const WeeklyHabitCard({
    super.key,
    required this.habit,
    required this.onTapCard,
    this.onLongPressCard,
    required this.onToggleDay,
    required this.onOpenDayLog,
  });

  @override
  Widget build(BuildContext context) {
    final palette = HabitPalette.of(context);
    final accent = habit.color;
    final today = dateOnly(DateTime.now());
    final days = List.generate(7, (i) => today.subtract(Duration(days: 6 - i)));
    final streak = habit.currentStreak(now: today);
    const weekdayLabels = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

    return GestureDetector(
      onTap: onTapCard,
      onLongPress: onLongPressCard,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: palette.card,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: palette.border),
        ),
        child: Column(
          children: [
            Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Center(
                    child: HabitIconGlyph.forHabit(habit, size: 19),
                  ),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        habit.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: palette.textPrimary,
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        habit.formattedTodayProgressSummary(now: today),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: habit.isCompletedOn(today, now: today)
                              ? accent
                              : palette.textMuted,
                          fontSize: 12,
                          fontWeight: habit.isCompletedOn(today, now: today)
                              ? FontWeight.w600
                              : FontWeight.w500,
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
                    color: accent.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.local_fire_department_rounded,
                        size: 13.5,
                        color: accent,
                      ),
                      const SizedBox(width: 3),
                      Text(
                        '$streak',
                        style: TextStyle(
                          color: accent,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: days.map((d) {
                final progress = habit.progressForDate(d, now: today);
                final done = progress >= 1.0;
                final slipped = progress <= -0.9;
                final shielded = progress < -0.3 && progress > -0.9;
                final partial = progress > 0.0 && progress < 1.0;
                final isToday = d == today;

                return Expanded(
                  child: Semantics(
                    button: true,
                    checked: done,
                    label:
                        '${habit.name} on ${weekdayLabels[d.weekday - 1]} ${d.day}',
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () {
                        if (habit.trackingType == TrackingType.measurement ||
                            habit.isQuit) {
                          HapticFeedback.lightImpact();
                          onOpenDayLog(d);
                        } else {
                          onToggleDay(d);
                        }
                      },
                      onLongPress: () {
                        HapticFeedback.mediumImpact();
                        onOpenDayLog(d);
                      },
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 54),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              width: 36,
                              height: 36,
                              padding: const EdgeInsets.all(2),
                              decoration: BoxDecoration(
                                color: slipped
                                    ? palette.danger.withValues(alpha: 0.22)
                                    : shielded
                                        ? const Color(0xFF38BDF8)
                                            .withValues(alpha: 0.26)
                                        : done
                                            ? accent
                                            : partial
                                                ? accent.withValues(
                                                    alpha:
                                                        0.25 + progress * 0.45,
                                                  )
                                                : Color.lerp(
                                                    palette.tileEmpty,
                                                    accent,
                                                    palette.isDark
                                                        ? 0.14
                                                        : 0.10,
                                                  )!,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: isToday
                                      ? (done ? palette.textPrimary : accent)
                                      : (done ? accent : palette.border),
                                  width: isToday ? 1.8 : 1.0,
                                ),
                              ),
                              child: Center(
                                child: slipped
                                    ? Icon(
                                        Icons.close_rounded,
                                        color: palette.danger,
                                        size: 17,
                                      )
                                    : shielded
                                        ? const Icon(
                                            Icons.shield_rounded,
                                            color: Color(0xFF38BDF8),
                                            size: 16,
                                          )
                                        : done
                                            ? const Icon(
                                                Icons.check_rounded,
                                                color: Colors.white,
                                                size: 18,
                                              )
                                            : FittedBox(
                                                fit: BoxFit.scaleDown,
                                                child: Text(
                                                  '${d.day}',
                                                  style: TextStyle(
                                                    color: partial
                                                        ? Colors.white
                                                        : palette.textSecondary,
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                                ),
                                              ),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              weekdayLabels[d.weekday - 1],
                              maxLines: 1,
                              style: TextStyle(
                                color: isToday ? accent : palette.textMuted,
                                fontSize: 11,
                                fontWeight:
                                    isToday ? FontWeight.w800 : FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }
}

class _HabitActionButton extends StatelessWidget {
  final Habit habit;
  final double todayValue;
  final double progress;
  final double size;
  final double minHitTarget;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  const _HabitActionButton({
    required this.habit,
    required this.todayValue,
    required this.progress,
    this.size = 48,
    this.minHitTarget = 48,
    required this.onTap,
    required this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final palette = HabitPalette.of(context);
    final accent = habit.color;
    final isDone = progress >= 1.0;
    final isSlipped = progress <= -0.9;

    final semanticLabel = habit.isQuit
        ? 'Check in abstinence or log slip for ${habit.name}'
        : (isDone
            ? '${habit.name} completed today, tap to undo'
            : 'Complete ${habit.name} for today');

    return Semantics(
      button: true,
      checked: isDone,
      label: semanticLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        onLongPress: onLongPress,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minWidth: math.max(size, minHitTarget),
            minHeight: math.max(size, minHitTarget),
          ),
          child: Center(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              width: size,
              height: size,
              decoration: BoxDecoration(
                color: isSlipped
                    ? palette.danger.withValues(alpha: 0.18)
                    : isDone
                        ? accent
                        : accent.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(size * 0.36),
                border: Border.all(
                  color: isSlipped
                      ? palette.danger.withValues(alpha: 0.65)
                      : isDone
                          ? accent
                          : accent.withValues(alpha: 0.42),
                  width: 1.3,
                ),
                boxShadow: isDone
                    ? [
                        BoxShadow(
                          color: accent.withValues(alpha: 0.32),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ]
                    : null,
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  if (!habit.isQuit && progress > 0 && progress < 1.0)
                    SizedBox(
                      width: size - 8,
                      height: size - 8,
                      child: CircularProgressIndicator(
                        value: progress,
                        strokeWidth: 2.5,
                        backgroundColor: accent.withValues(alpha: 0.18),
                        valueColor: AlwaysStoppedAnimation<Color>(accent),
                      ),
                    ),
                  _buildCenterIcon(palette, accent, isDone, isSlipped),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCenterIcon(
    HabitPalette palette,
    Color accent,
    bool isDone,
    bool isSlipped,
  ) {
    if (habit.isQuit) {
      if (isSlipped) {
        return Icon(
          Icons.warning_amber_rounded,
          color: palette.danger,
          size: size * 0.48,
        );
      }
      return Icon(
        Icons.shield_rounded,
        color: isDone ? Colors.white : accent,
        size: size * 0.46,
      );
    }

    if (isDone) {
      return Icon(
        Icons.check_rounded,
        color: Colors.white,
        size: size * 0.52,
      );
    }

    if (habit.trackingType == TrackingType.count) {
      return Icon(Icons.add_rounded, color: accent, size: size * 0.54);
    }

    if (habit.trackingType == TrackingType.measurement) {
      return Icon(Icons.tune_rounded, color: accent, size: size * 0.45);
    }

    return Icon(
      Icons.check_rounded,
      color: accent.withValues(alpha: 0.85),
      size: size * 0.48,
    );
  }
}
