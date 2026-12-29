import 'package:flutter/material.dart';
import 'package:intl/intl.dart' hide TextDirection;
import '../models/habit.dart';
import '../theme/app_theme.dart';

class MonthHeaderPlacement {
  final int columnIndex;
  final double xPx;
  final String label;

  const MonthHeaderPlacement({
    required this.columnIndex,
    required this.xPx,
    required this.label,
  });
}

/// Collision-free month header placement algorithm (Blueprint 6.3).
/// Guarantees `Aug` and `Sep` NEVER overlap at the leading edge of a multi-week grid.
List<MonthHeaderPlacement> computeNonOverlappingMonthHeaders({
  required List<DateTime> weekStartDates,
  required double columnPitchPx,
  double minLabelSpacingPx = 38.0,
}) {
  final placements = <MonthHeaderPlacement>[];
  int? prevMonth;

  for (var col = 0; col < weekStartDates.length; col++) {
    final weekEnd = weekStartDates[col].add(const Duration(days: 6));
    final month = weekEnd.month;
    if (month != prevMonth) {
      final xPx = col * columnPitchPx;
      if (placements.isNotEmpty &&
          (xPx - placements.last.xPx) < minLabelSpacingPx) {
        if (col <= 2) {
          placements.removeLast();
        } else {
          prevMonth = month;
          continue;
        }
      }
      placements.add(
        MonthHeaderPlacement(
          columnIndex: col,
          xPx: xPx,
          label: DateFormat('MMM').format(DateTime(weekEnd.year, month, 1)),
        ),
      );
      prevMonth = month;
    }
  }
  return placements;
}

/// Signature HabitKit-inspired contribution tile grid with:
/// - Collision-free month headers
/// - Frosted-ice Streak Shield tiles (`progress == -0.5`)
/// - Calm Rest / Pause tiles (`progress == -0.25`)
/// - Smart frequency dot-bridges on unscheduled `specificDays` rest days
/// - Single CustomPainter per grid for effortless 120fps scrolling
class HabitHeatmapGrid extends StatelessWidget {
  final Habit habit;
  final int weeks;
  final double tileSize;
  final double spacing;
  final double borderRadius;
  final int weekStartDay; // 1=Mon, 7=Sun
  final bool scrollable;
  final bool showMonthLabels;
  final Color? emptyTileOverride;
  final Color? labelColorOverride;
  final ValueChanged<DateTime>? onDayTap;

  const HabitHeatmapGrid({
    super.key,
    required this.habit,
    this.weeks = 24,
    this.tileSize = 11.5,
    this.spacing = 3.4,
    this.borderRadius = 4.0,
    this.weekStartDay = 1,
    this.scrollable = true,
    this.showMonthLabels = false,
    this.emptyTileOverride,
    this.labelColorOverride,
    this.onDayTap,
  });

  DateTime _startOfWeek(DateTime d) {
    final normalized = dateOnly(d);
    if (weekStartDay == 7) {
      final offset = normalized.weekday % 7;
      return normalized.subtract(Duration(days: offset));
    }
    return normalized.subtract(Duration(days: normalized.weekday - 1));
  }

  @override
  Widget build(BuildContext context) {
    final palette = HabitPalette.of(context);
    final today = dateOnly(DateTime.now());
    final currentWeekStart = _startOfWeek(today);
    final gridStart = currentWeekStart.subtract(Duration(days: (weeks - 1) * 7));

    final monthHeaderHeight = showMonthLabels ? 16.0 : 0.0;
    final gridWidth = weeks * tileSize + (weeks - 1) * spacing;
    final gridHeight = 7 * tileSize + 6 * spacing + monthHeaderHeight;

    final emptyColor = emptyTileOverride ??
        Color.lerp(
          palette.tileEmpty,
          habit.color,
          palette.isDark ? 0.14 : 0.11,
        )!;
    final labelColor = labelColorOverride ?? palette.textMuted;

    Widget canvas = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapUp: onDayTap == null
          ? null
          : (details) {
              final dx = details.localPosition.dx;
              final dy = details.localPosition.dy - monthHeaderHeight;
              if (dy < 0) return;
              final step = tileSize + spacing;
              final col = (dx / step).floor();
              final row = (dy / step).floor();
              if (col >= 0 && col < weeks && row >= 0 && row < 7) {
                final tapped = gridStart.add(Duration(days: col * 7 + row));
                if (!tapped.isAfter(today)) {
                  onDayTap!(tapped);
                }
              }
            },
      child: CustomPaint(
        size: Size(gridWidth, gridHeight),
        painter: _HeatmapPainter(
          habit: habit,
          gridStart: gridStart,
          today: today,
          weeks: weeks,
          tileSize: tileSize,
          spacing: spacing,
          borderRadius: borderRadius,
          monthHeaderHeight: monthHeaderHeight,
          showMonthLabels: showMonthLabels,
          emptyColor: emptyColor,
          dangerColor: palette.danger,
          todayRingColor: palette.textPrimary,
          labelColor: labelColor,
        ),
      ),
    );

    if (!scrollable) {
      return SizedBox(width: gridWidth, height: gridHeight, child: canvas);
    }

    return SizedBox(
      height: gridHeight,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        reverse: true,
        physics: const BouncingScrollPhysics(),
        child: canvas,
      ),
    );
  }
}

class _HeatmapPainter extends CustomPainter {
  final Habit habit;
  final DateTime gridStart;
  final DateTime today;
  final int weeks;
  final double tileSize;
  final double spacing;
  final double borderRadius;
  final double monthHeaderHeight;
  final bool showMonthLabels;
  final Color emptyColor;
  final Color dangerColor;
  final Color todayRingColor;
  final Color labelColor;

  _HeatmapPainter({
    required this.habit,
    required this.gridStart,
    required this.today,
    required this.weeks,
    required this.tileSize,
    required this.spacing,
    required this.borderRadius,
    required this.monthHeaderHeight,
    required this.showMonthLabels,
    required this.emptyColor,
    required this.dangerColor,
    required this.todayRingColor,
    required this.labelColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final accent = habit.color;
    final fillPaint = Paint()..style = PaintingStyle.fill;
    final radius = Radius.circular(borderRadius);
    final step = tileSize + spacing;

    if (showMonthLabels) {
      final weekStarts = List<DateTime>.generate(
        weeks,
        (c) => gridStart.add(Duration(days: c * 7)),
      );
      final headers = computeNonOverlappingMonthHeaders(
        weekStartDates: weekStarts,
        columnPitchPx: step,
      );
      for (final h in headers) {
        final tp = TextPainter(
          text: TextSpan(
            text: h.label,
            style: TextStyle(
              color: labelColor,
              fontSize: 9.5,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.2,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, Offset(h.xPx, 0));
      }
    }

    const frostCyan = Color(0xFF38BDF8);

    for (var col = 0; col < weeks; col++) {
      final x = col * step;

      for (var row = 0; row < 7; row++) {
        final day = gridStart.add(Duration(days: col * 7 + row));
        final y = monthHeaderHeight + row * step;
        final rect = Rect.fromLTWH(x, y, tileSize, tileSize);
        final rrect = RRect.fromRectAndRadius(rect, radius);

        final isFuture = day.isAfter(today);
        final isToday = day.year == today.year &&
            day.month == today.month &&
            day.day == today.day;

        if (isFuture) {
          fillPaint.color = emptyColor.withValues(alpha: 0.32);
          canvas.drawRRect(rrect, fillPaint);
          continue;
        }

        final progress = habit.progressForDate(day, now: today);

        if (progress <= -0.9) {
          // Quit habit slip day
          fillPaint.color = dangerColor.withValues(alpha: 0.28);
          canvas.drawRRect(rrect, fillPaint);
          final slashPaint = Paint()
            ..color = dangerColor.withValues(alpha: 0.85)
            ..strokeWidth = 1.4
            ..strokeCap = StrokeCap.round;
          canvas.drawLine(
            Offset(x + 2.8, y + tileSize - 2.8),
            Offset(x + tileSize - 2.8, y + 2.8),
            slashPaint,
          );
        } else if (progress < -0.3) {
          // Frosted-ice Streak Shield tile (-0.5)
          fillPaint.color = frostCyan.withValues(alpha: 0.28);
          canvas.drawRRect(rrect, fillPaint);
          final frostBorder = Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.2
            ..color = frostCyan.withValues(alpha: 0.85);
          canvas.drawRRect(rrect.deflate(0.5), frostBorder);
          // Mini frosted diamond/shield core
          fillPaint.color = Colors.white.withValues(alpha: 0.88);
          canvas.drawCircle(rect.center, (tileSize * 0.17).clamp(1.3, 2.6), fillPaint);
        } else if (progress < 0.0) {
          // Intentional Rest / Pause Mode tile (-0.25)
          fillPaint.color = emptyColor.withValues(alpha: 0.52);
          canvas.drawRRect(rrect, fillPaint);
          final pausePaint = Paint()
            ..color = labelColor.withValues(alpha: 0.55)
            ..strokeWidth = 1.1
            ..strokeCap = StrokeCap.round;
          final cx = rect.center.dx;
          final cy = rect.center.dy;
          canvas.drawLine(Offset(cx - 2, cy - 1.3), Offset(cx + 2, cy - 1.3), pausePaint);
          canvas.drawLine(Offset(cx - 2, cy + 1.3), Offset(cx + 2, cy + 1.3), pausePaint);
        } else if (progress >= 1.0) {
          fillPaint.color = accent;
          canvas.drawRRect(rrect, fillPaint);
        } else if (progress > 0.0) {
          final double steppedAlpha;
          if (progress < 0.34) {
            steppedAlpha = 0.32;
          } else if (progress < 0.67) {
            steppedAlpha = 0.56;
          } else if (progress < 0.99) {
            steppedAlpha = 0.80;
          } else {
            steppedAlpha = 1.0;
          }
          fillPaint.color = accent.withValues(alpha: steppedAlpha);
          canvas.drawRRect(rrect, fillPaint);
        } else {
          fillPaint.color = emptyColor;
          canvas.drawRRect(rrect, fillPaint);

          // Smart Weekly Frequency Bridge dot on unscheduled days (e.g. Tue/Thu on Mon·Wed·Fri)
          if (!habit.isQuit &&
              habit.frequencyType == FrequencyType.specificDays &&
              !habit.isScheduledOn(day) &&
              !day.isBefore(dateOnly(habit.createdAt.toLocal()))) {
            fillPaint.color = accent.withValues(alpha: 0.34);
            canvas.drawCircle(
              rect.center,
              (tileSize * 0.14).clamp(1.2, 2.1),
              fillPaint,
            );
          }
        }

        if (isToday) {
          final ringPaint = Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.35
            ..color = progress >= 1.0
                ? todayRingColor.withValues(alpha: 0.85)
                : accent.withValues(alpha: 0.9);
          canvas.drawRRect(rrect.deflate(0.6), ringPaint);
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _HeatmapPainter oldDelegate) {
    return oldDelegate.habit != habit ||
        oldDelegate.weeks != weeks ||
        oldDelegate.emptyColor != emptyColor ||
        oldDelegate.tileSize != tileSize;
  }
}
