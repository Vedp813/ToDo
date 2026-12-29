import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../models/habit.dart';
import '../theme/app_theme.dart';

/// Bar chart showing weekly completions over the last 8 weeks with count labels
/// anchored directly atop each bar (zero empty black void).
class WeeklyCompletionsChart extends StatelessWidget {
  final List<int> weeklyCounts; // length 8, each 0..7
  final Color accent;

  const WeeklyCompletionsChart({
    super.key,
    required this.weeklyCounts,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    final palette = HabitPalette.of(context);
    final maxVal = math.max(7, weeklyCounts.fold<int>(1, math.max));

    return SizedBox(
      height: 132,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final maxBarArea = (constraints.maxHeight - 44.0).clamp(24.0, 120.0);
          return Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: List.generate(weeklyCounts.length, (i) {
              final count = weeklyCounts[i];
              final frac = (count / maxVal).clamp(0.0, 1.0);
              final barH = math.max(7.0, maxBarArea * frac);
              final isLatest = i == weeklyCounts.length - 1;
              final label =
                  isLatest ? 'Now' : 'W-${weeklyCounts.length - 1 - i}';

              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Text(
                        '$count',
                        maxLines: 1,
                        style: TextStyle(
                          color: count > 0
                              ? palette.textPrimary
                              : palette.textMuted,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 260),
                        height: barH,
                        width: 22,
                        decoration: BoxDecoration(
                          color: count == 0
                              ? palette.tileEmpty
                              : isLatest
                                  ? accent
                                  : accent.withValues(alpha: 0.65),
                          borderRadius: BorderRadius.circular(7),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: isLatest ? accent : palette.textMuted,
                          fontSize: 10,
                          fontWeight:
                              isLatest ? FontWeight.w700 : FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
          );
        },
      ),
    );
  }
}

/// Weekday consistency breakdown (Mon..Sun).
class WeekdayBreakdownChart extends StatelessWidget {
  final Map<int, int> counts; // 1..7
  final Color accent;

  const WeekdayBreakdownChart({
    super.key,
    required this.counts,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    final palette = HabitPalette.of(context);
    const labels = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final maxVal = counts.values.fold<int>(1, math.max);

    return Column(
      children: List.generate(7, (idx) {
        final dayNum = idx + 1;
        final val = counts[dayNum] ?? 0;
        final frac = maxVal == 0 ? 0.0 : (val / maxVal).clamp(0.0, 1.0);
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            children: [
              SizedBox(
                width: 42,
                child: Text(
                  labels[idx],
                  maxLines: 1,
                  style: TextStyle(
                    color: palette.textSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: Container(
                    height: 10,
                    color: palette.tileEmpty,
                    alignment: Alignment.centerLeft,
                    child: FractionallySizedBox(
                      widthFactor: frac,
                      child: Container(
                        decoration: BoxDecoration(
                          color: accent,
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              SizedBox(
                width: 30,
                child: Text(
                  '$val',
                  textAlign: TextAlign.right,
                  maxLines: 1,
                  style: TextStyle(
                    color: palette.textPrimary,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        );
      }),
    );
  }
}

/// Combined contribution heatmap across ALL active habits (for Insights & Year in Pixels).
class CombinedActivityHeatmap extends StatelessWidget {
  final List<Habit> habits;
  final int weeks;
  final int weekStartDay;
  final bool scrollable;

  const CombinedActivityHeatmap({
    super.key,
    required this.habits,
    this.weeks = 20,
    this.weekStartDay = 1,
    this.scrollable = true,
  });

  @override
  Widget build(BuildContext context) {
    final palette = HabitPalette.of(context);
    final today = dateOnly(DateTime.now());
    final offset = weekStartDay == 7 ? today.weekday % 7 : today.weekday - 1;
    final currentWeekStart = today.subtract(Duration(days: offset));
    final gridStart =
        currentWeekStart.subtract(Duration(days: (weeks - 1) * 7));

    const tileSize = 12.5;
    const spacing = 3.5;
    final width = weeks * tileSize + (weeks - 1) * spacing;
    final height = 7 * tileSize + 6 * spacing;

    final paintWidget = CustomPaint(
      size: Size(width, height),
      painter: _CombinedHeatmapPainter(
        habits: habits,
        gridStart: gridStart,
        today: today,
        weeks: weeks,
        tileSize: tileSize,
        spacing: spacing,
        accent: palette.accent,
        emptyColor: palette.tileEmpty,
      ),
    );

    if (!scrollable) {
      return FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: SizedBox(width: width, height: height, child: paintWidget),
      );
    }

    return SizedBox(
      height: height,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        reverse: true,
        physics: const BouncingScrollPhysics(),
        child: paintWidget,
      ),
    );
  }
}

class _CombinedHeatmapPainter extends CustomPainter {
  final List<Habit> habits;
  final DateTime gridStart;
  final DateTime today;
  final int weeks;
  final double tileSize;
  final double spacing;
  final Color accent;
  final Color emptyColor;

  _CombinedHeatmapPainter({
    required this.habits,
    required this.gridStart,
    required this.today,
    required this.weeks,
    required this.tileSize,
    required this.spacing,
    required this.accent,
    required this.emptyColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..style = PaintingStyle.fill;
    final step = tileSize + spacing;
    const radius = Radius.circular(3.5);

    for (var col = 0; col < weeks; col++) {
      for (var row = 0; row < 7; row++) {
        final day = gridStart.add(Duration(days: col * 7 + row));
        final rect = Rect.fromLTWH(col * step, row * step, tileSize, tileSize);
        final rrect = RRect.fromRectAndRadius(rect, radius);

        if (day.isAfter(today)) {
          paint.color = emptyColor.withValues(alpha: 0.3);
          canvas.drawRRect(rrect, paint);
          continue;
        }

        if (habits.isEmpty) {
          paint.color = emptyColor;
          canvas.drawRRect(rrect, paint);
          continue;
        }

        var done = 0;
        for (final h in habits) {
          if (h.isCompletedOn(day, now: today)) done++;
        }
        final ratio = done / habits.length;

        if (ratio <= 0) {
          paint.color = emptyColor;
        } else {
          paint.color = accent.withValues(
            alpha: (0.24 + ratio * 0.76).clamp(0.24, 1.0),
          );
        }
        canvas.drawRRect(rrect, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _CombinedHeatmapPainter oldDelegate) => true;
}
