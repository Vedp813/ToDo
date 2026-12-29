import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../state/habit_store.dart';
import '../theme/app_theme.dart';

/// Calm, compassionate Daily Momentum & Streak Sanctuary showcasing:
/// - Active & Best Streaks
/// - Earned Streak Freeze Shields (`0..3` 🛡️, awarded +1 every 7 days)
/// - Quick Intentional Rest / Travel Pause status
Future<void> showStreakSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    useSafeArea: true,
    constraints: const BoxConstraints(maxWidth: 520),
    builder: (_) => const _StreakSheet(),
  );
}

class _StreakSheet extends StatelessWidget {
  const _StreakSheet();

  static const _weekdayShort = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

  @override
  Widget build(BuildContext context) {
    final store = HabitStoreScope.of(context);
    final p = HabitPalette.of(context);
    final days = store.last7DaysRhythm;
    final currentStreak = store.overallCurrentStreak;
    final shields = store.totalAvailableShields;
    const frostCyan = Color(0xFF38BDF8);

    return Container(
      decoration: BoxDecoration(
        color: p.bgMiddle,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border.all(color: p.border),
      ),
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          22,
          12,
          22,
          MediaQuery.of(context).padding.bottom + 24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: p.textMuted.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Daily Rhythm',
                    style: TextStyle(
                      color: p.textPrimary,
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Close',
                  onPressed: () => Navigator.of(context).pop(),
                  icon: Icon(Icons.close_rounded, color: p.textMuted, size: 22),
                ),
              ],
            ),
            const SizedBox(height: 10),

            // Hero glowing flame emblem
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
              decoration: BoxDecoration(
                color: p.accentSoft,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: p.accent.withValues(alpha: 0.55),
                  width: 1.4,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.local_fire_department_rounded,
                    color: p.accent,
                    size: 32,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '$currentStreak',
                    style: TextStyle(
                      color: p.textPrimary,
                      fontSize: 30,
                      fontWeight: FontWeight.w900,
                      height: 1.0,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Text(
              currentStreak == 1
                  ? '1 Day Active Streak'
                  : '$currentStreak Days Active Streak',
              style: TextStyle(
                color: p.textPrimary,
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Every 7 consecutive days awards +1 Streak Shield to protect against life\'s surprises.',
              textAlign: TextAlign.center,
              style: TextStyle(color: p.textMuted, fontSize: 13),
            ),

            const SizedBox(height: 16),

            // Compassionate Streak Shields & Rest Mode Pill
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              decoration: BoxDecoration(
                color: frostCyan.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: frostCyan.withValues(alpha: 0.40)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.shield_rounded, color: frostCyan, size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      '$shields Streak ${shields == 1 ? 'Shield' : 'Shields'} Available',
                      style: TextStyle(
                        color: p.textPrimary,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  TextButton(
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      minimumSize: const Size(48, 36),
                    ),
                    onPressed: () {
                      HapticFeedback.selectionClick();
                      store.setGlobalRestMode(
                        days: store.isGlobalRestModeActive ? 0 : 3,
                      );
                    },
                    child: Text(
                      store.isGlobalRestModeActive ? 'Resume' : 'Pause 3d',
                      style: const TextStyle(
                        color: frostCyan,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // 7-day rhythm strip
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
              decoration: BoxDecoration(
                color: p.card,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: p.border),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: List.generate(days.length, (i) {
                  final item = days[i];
                  final isToday = i == days.length - 1;
                  final anyDone = item.done > 0;
                  final allDone = item.total > 0 && item.done >= item.total;
                  final dayLetter = _weekdayShort[item.date.weekday - 1];

                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 240),
                        width: 35,
                        height: 35,
                        decoration: BoxDecoration(
                          color: allDone
                              ? p.accent
                              : anyDone
                                  ? p.accent.withValues(alpha: 0.32)
                                  : p.tileEmpty,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: isToday
                                ? p.accent
                                : anyDone
                                    ? p.accent.withValues(alpha: 0.7)
                                    : p.border,
                            width: isToday ? 2.0 : 1.0,
                          ),
                        ),
                        child: Center(
                          child: allDone
                              ? Icon(
                                  Icons.check_rounded,
                                  size: 18,
                                  color: p.onAccent,
                                )
                              : Text(
                                  '${item.date.day}',
                                  style: TextStyle(
                                    color:
                                        anyDone ? p.textPrimary : p.textMuted,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        dayLetter,
                        style: TextStyle(
                          color: isToday ? p.accent : p.textMuted,
                          fontSize: 11.5,
                          fontWeight:
                              isToday ? FontWeight.w800 : FontWeight.w600,
                        ),
                      ),
                    ],
                  );
                }),
              ),
            ),

            const SizedBox(height: 14),

            Row(
              children: [
                Expanded(
                  child: _MetricTile(
                    value: '${store.overallBestStreak}d',
                    label: 'Best Streak',
                    palette: p,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _MetricTile(
                    value: '${store.totalCompletionsAllHabits}',
                    label: 'Total Wins',
                    palette: p,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _MetricTile(
                    value:
                        '${store.todayCompletedCount}/${store.allActiveHabits.length}',
                    label: 'Done Today',
                    palette: p,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _MetricTile extends StatelessWidget {
  final String value;
  final String label;
  final HabitPalette palette;

  const _MetricTile({
    required this.value,
    required this.label,
    required this.palette,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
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
              color: palette.textPrimary,
              fontSize: 18,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: palette.textMuted,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
