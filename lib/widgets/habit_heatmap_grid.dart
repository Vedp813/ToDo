import 'package:flutter/material.dart';
import 'package:intl/intl.dart' hide TextDirection;
import '../models/habit.dart';
import '../theme/app_theme.dart';

/// Signature HabitKit-inspired GitHub contribution tile grid.
/// Uses a single CustomPainter per grid for effortless 120fps scrolling.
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
      // Sunday = 0 offset
      final offset = normalized.weekday % 7;
      return normalized.subtract(Duration(days: offset));
    }
    // Monday = 0 offset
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
        reverse: true, // Anchors TODAY on the right edge!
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

    int? lastMonth;

    for (var col = 0; col < weeks; col++) {
      final colStart = gridStart.add(Duration(days: col * 7));
      final x = col * step;

      if (showMonthLabels && colStart.month != lastMonth) {
        lastMonth = colStart.month;
        final label = DateFormat('MMM').format(colStart);
        final tp = TextPainter(
          text: TextSpan(
            text: label,
            style: TextStyle(
              color: labelColor,
              fontSize: 9.5,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.2,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, Offset(x, 0));
      }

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

        if (progress < 0) {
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
        } else if (progress >= 1.0) {
          fillPaint.color = accent;
          canvas.drawRRect(rrect, fillPaint);
        } else if (progress > 0.0) {
          // HabitKit-style 4-tier stepped shading for count/measurement progress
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
