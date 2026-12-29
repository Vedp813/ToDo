import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/habit.dart';
import '../services/home_widget_service.dart';
import '../state/habit_store.dart';
import '../theme/app_theme.dart';
import 'habit_heatmap_grid.dart';
import 'habit_icon.dart';

/// Three HabitKit-style Home Screen Widget formats supported natively on iOS & Android.
enum HabitWidgetPreviewStyle {
  mediumGrid('Medium Grid', '4×2'),
  smallTile('Small Tile', '2×2'),
  multiHabitList('Multi-Habit', '4×3');

  final String label;
  final String sizeBadge;
  const HabitWidgetPreviewStyle(this.label, this.sizeBadge);
}

/// Live visual preview of To-Done's HabitKit-style Home Screen Widgets.
class HabitWidgetPreviewCard extends StatelessWidget {
  final HabitStore store;
  final HabitWidgetPreviewStyle style;

  const HabitWidgetPreviewCard({
    super.key,
    required this.store,
    this.style = HabitWidgetPreviewStyle.mediumGrid,
  });

  List<Habit> _previewHabits() {
    final active = store.allActiveHabits;
    if (active.isNotEmpty) return active;
    final created = DateTime.now().subtract(const Duration(days: 30)).toUtc();
    final now = DateTime.now().toUtc();
    return [
      Habit(
        id: 'preview_1',
        name: 'Move Your Body',
        description: '30m daily movement',
        icon: 'fitness',
        colorHex: '#8B5CF6',
        createdAt: created,
        updatedAt: now,
      ),
      Habit(
        id: 'preview_2',
        name: 'Hydrate',
        description: '8 glasses of water',
        icon: 'water',
        colorHex: '#38BDF8',
        createdAt: created,
        updatedAt: now,
      ),
      Habit(
        id: 'preview_3',
        name: 'Read Daily',
        description: '20 pages',
        icon: 'book',
        colorHex: '#10B981',
        createdAt: created,
        updatedAt: now,
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    switch (style) {
      case HabitWidgetPreviewStyle.smallTile:
        return Center(child: _buildSmallTile(context));
      case HabitWidgetPreviewStyle.multiHabitList:
        return _buildMultiHabitList(context);
      case HabitWidgetPreviewStyle.mediumGrid:
        return _buildMediumGrid(context);
    }
  }

  Widget _buildMediumGrid(BuildContext context) {
    final p = HabitPalette.of(context);
    final active = store.allActiveHabits;
    final sample = _previewHabits().first;
    final accent = sample.color;
    final streak = active.isNotEmpty ? sample.currentStreak() : 14;
    final doneToday =
        active.isNotEmpty ? sample.isCompletedOn(DateTime.now()) : true;
    final emptyTint =
        Color.lerp(p.tileEmpty, accent, p.isDark ? 0.16 : 0.12)!;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [p.surface, p.card],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: accent.withValues(alpha: 0.42),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: p.isDark ? 0.28 : 0.08),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Center(
                  child: HabitIconGlyph.forHabit(sample, size: 19),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      sample.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: p.textPrimary,
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Row(
                      children: [
                        Icon(
                          Icons.local_fire_department_rounded,
                          size: 13,
                          color: accent,
                        ),
                        const SizedBox(width: 3),
                        Expanded(
                          child: Text(
                            '${streak}d streak · 1-tap check-in',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: p.textSecondary,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: doneToday ? accent : accent.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: doneToday ? accent : accent.withValues(alpha: 0.42),
                  ),
                ),
                child: Icon(
                  doneToday ? Icons.check_rounded : Icons.add_rounded,
                  size: 18,
                  color: doneToday ? Colors.white : accent,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, constraints) {
              const tileSize = 10.4;
              const gap = 3.0;
              final dynamicWeeks = ((constraints.maxWidth + gap) /
                      (tileSize + gap))
                  .floor()
                  .clamp(16, 36);
              if (active.isNotEmpty) {
                return SizedBox(
                  width: double.infinity,
                  child: FittedBox(
                    fit: BoxFit.fitWidth,
                    alignment: Alignment.centerLeft,
                    child: HabitHeatmapGrid(
                      habit: sample,
                      weeks: dynamicWeeks,
                      tileSize: tileSize,
                      spacing: gap,
                      weekStartDay: store.weekStartDay,
                    ),
                  ),
                );
              }
              return Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: List.generate(dynamicWeeks, (col) {
                  return Column(
                    children: List.generate(5, (row) {
                      final lit = (col + row) % 3 != 0;
                      return Container(
                        width: 10.5,
                        height: 10.5,
                        margin: EdgeInsets.only(bottom: row == 4 ? 0 : 3),
                        decoration: BoxDecoration(
                          color: lit ? accent : emptyTint,
                          borderRadius: BorderRadius.circular(3.2),
                        ),
                      );
                    }),
                  );
                }),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildSmallTile(BuildContext context) {
    final p = HabitPalette.of(context);
    final active = store.allActiveHabits;
    final sample = _previewHabits().first;
    final accent = sample.color;
    final streak = active.isNotEmpty ? sample.currentStreak() : 14;
    final doneToday =
        active.isNotEmpty ? sample.isCompletedOn(DateTime.now()) : true;
    final emptyTint =
        Color.lerp(p.tileEmpty, accent, p.isDark ? 0.16 : 0.12)!;

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 204),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [p.surface, p.card],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: accent.withValues(alpha: 0.45),
            width: 1.2,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: p.isDark ? 0.28 : 0.08),
              blurRadius: 18,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Center(
                    child: HabitIconGlyph.forHabit(sample, size: 16),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    '${streak}d',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: accent,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: doneToday ? accent : accent.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Icon(
                    doneToday ? Icons.check_rounded : Icons.add_rounded,
                    size: 16,
                    color: doneToday ? Colors.white : accent,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              sample.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: p.textPrimary,
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 10),
            if (active.isNotEmpty)
              HabitHeatmapGrid(
                habit: sample,
                weeks: 9,
                tileSize: 9.8,
                spacing: 2.6,
                borderRadius: 2.8,
                weekStartDay: store.weekStartDay,
              )
            else
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: List.generate(8, (col) {
                  return Column(
                    children: List.generate(5, (row) {
                      final lit = (col + row) % 3 != 0;
                      return Container(
                        width: 10,
                        height: 10,
                        margin: EdgeInsets.only(bottom: row == 4 ? 0 : 2.6),
                        decoration: BoxDecoration(
                          color: lit ? accent : emptyTint,
                          borderRadius: BorderRadius.circular(2.8),
                        ),
                      );
                    }),
                  );
                }),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildMultiHabitList(BuildContext context) {
    final p = HabitPalette.of(context);
    final active = store.allActiveHabits;
    final rows = _previewHabits().take(4).toList();
    final today = dateOnly(DateTime.now());
    final doneCount = active.isNotEmpty
        ? rows.where((h) => h.isCompletedOn(today, now: today)).length
        : 2;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(15, 13, 15, 14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [p.surface, p.card],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: p.accent.withValues(alpha: 0.38),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: p.isDark ? 0.28 : 0.08),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'TODAY\'S HABITS',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: p.textMuted,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.9,
                  ),
                ),
              ),
              Text(
                '$doneCount/${rows.length} done',
                style: TextStyle(
                  color: p.accent,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          for (var r = 0; r < rows.length; r++) ...[
            _MultiHabitPreviewRow(
              habit: rows[r],
              rowIndex: r,
              isLive: active.isNotEmpty,
              today: today,
              palette: p,
            ),
            if (r < rows.length - 1) const SizedBox(height: 8),
          ],
        ],
      ),
    );
  }
}

class _MultiHabitPreviewRow extends StatelessWidget {
  final Habit habit;
  final int rowIndex;
  final bool isLive;
  final DateTime today;
  final HabitPalette palette;

  const _MultiHabitPreviewRow({
    required this.habit,
    required this.rowIndex,
    required this.isLive,
    required this.today,
    required this.palette,
  });

  @override
  Widget build(BuildContext context) {
    final accent = habit.color;
    final emptyTint =
        Color.lerp(palette.tileEmpty, accent, palette.isDark ? 0.16 : 0.12)!;
    final doneToday =
        isLive ? habit.isCompletedOn(today, now: today) : rowIndex != 1;

    return Row(
      children: [
        Container(
          width: 24,
          height: 24,
          decoration: BoxDecoration(
            color: accent.withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(7),
          ),
          child: Center(
            child: HabitIconGlyph.forHabit(habit, size: 13),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            habit.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: palette.textPrimary,
              fontSize: 12.8,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        const SizedBox(width: 6),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(7, (dIdx) {
            final day = today.subtract(Duration(days: 6 - dIdx));
            final double prog = isLive
                ? habit.progressForDate(day, now: today)
                : ((rowIndex + dIdx) % 3 == 0 ? 0.0 : 1.0);
            final Color cellColor = prog >= 1.0
                ? accent
                : (prog > 0.0
                    ? accent.withValues(alpha: 0.55)
                    : emptyTint);
            return Container(
              width: 10,
              height: 10,
              margin: const EdgeInsets.only(right: 2.5),
              decoration: BoxDecoration(
                color: cellColor,
                borderRadius: BorderRadius.circular(3),
              ),
            );
          }),
        ),
        const SizedBox(width: 6),
        Container(
          width: 24,
          height: 24,
          decoration: BoxDecoration(
            color: doneToday ? accent : accent.withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(7.5),
            border: Border.all(
              color: doneToday ? accent : accent.withValues(alpha: 0.42),
            ),
          ),
          child: Icon(
            doneToday ? Icons.check_rounded : Icons.add_rounded,
            size: 14,
            color: doneToday ? Colors.white : accent,
          ),
        ),
      ],
    );
  }
}

/// Interactive HabitKit 3-Widget Gallery & 1-Tap Home Screen Pin Sheet.
Future<void> showWidgetGuideSheet(BuildContext context, HabitStore store) {
  unawaited(
    HomeWidgetService.instance.syncWidgets(
      store.allActiveHabits,
      weekStartDay: store.weekStartDay,
    ),
  );

  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    constraints: const BoxConstraints(maxWidth: 540),
    builder: (_) => _WidgetGuideSheet(store: store),
  );
}

class _WidgetGuideSheet extends StatefulWidget {
  final HabitStore store;

  const _WidgetGuideSheet({required this.store});

  @override
  State<_WidgetGuideSheet> createState() => _WidgetGuideSheetState();
}

class _WidgetGuideSheetState extends State<_WidgetGuideSheet> {
  HabitWidgetPreviewStyle _style = HabitWidgetPreviewStyle.mediumGrid;

  @override
  Widget build(BuildContext context) {
    final p = HabitPalette.of(context);
    final isIOS = defaultTargetPlatform == TargetPlatform.iOS;
    final isMulti = _style == HabitWidgetPreviewStyle.multiHabitList;

    final steps = isIOS
        ? [
            (
              'Long-press Home Screen',
              'Hold any empty area on your iPhone Home Screen.',
            ),
            (
              'Tap Edit → Add Widget (+)',
              'Search "To-Done" in the iOS widget gallery.',
            ),
            (
              isMulti ? 'Add "Habit List"' : 'Add "Habit Grid"',
              isMulti
                  ? 'Check off multiple habits with 7-day streak strips.'
                  : 'Pick Small or Medium, then Edit Widget to choose any habit.',
            ),
          ]
        : [
            (
              'Pin Below or Hold Home Screen',
              'Tap Pin below, or hold an empty spot on Home Screen → Widgets.',
            ),
            (
              isMulti
                  ? 'Choose "To-Done Multi-Habit List"'
                  : 'Choose "To-Done Habit Grid"',
              isMulti
                  ? 'Shows up to 4 habits with 7-day strips & check-in buttons.'
                  : 'Resize Small (2×2) or Medium (4×2) & pick your habit.',
            ),
            (
              '1-Tap Home Screen Check-In',
              'Tap check right on your Home Screen — updates instantly offline.',
            ),
          ];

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
          MediaQuery.of(context).padding.bottom + 18,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: p.textMuted.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Home Screen Widgets',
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
            const SizedBox(height: 6),
            // 3-Style Widget Gallery Switcher
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: p.card,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: p.border),
              ),
              child: Row(
                children: HabitWidgetPreviewStyle.values.map((s) {
                  final selected = _style == s;
                  return Expanded(
                    child: GestureDetector(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() => _style = s);
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        padding: const EdgeInsets.symmetric(
                          vertical: 8,
                          horizontal: 6,
                        ),
                        decoration: BoxDecoration(
                          color: selected ? p.accent : Colors.transparent,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          s.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: selected ? p.onAccent : p.textSecondary,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 14),
            HabitWidgetPreviewCard(store: widget.store, style: _style),
            const SizedBox(height: 18),
            for (var i = 0; i < steps.length; i++) ...[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 26,
                    height: 26,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: p.accentSoft,
                      shape: BoxShape.circle,
                      border: Border.all(color: p.accent.withValues(alpha: 0.5)),
                    ),
                    child: Text(
                      '${i + 1}',
                      style: TextStyle(
                        color: p.accent,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          steps[i].$1,
                          style: TextStyle(
                            color: p.textPrimary,
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          steps[i].$2,
                          style: TextStyle(
                            color: p.textSecondary,
                            fontSize: 12.5,
                            height: 1.42,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (i < steps.length - 1) const SizedBox(height: 10),
            ],
            const SizedBox(height: 16),
            if (!isIOS && !kIsWeb)
              Row(
                children: [
                  SizedBox(
                    height: 48,
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: p.border),
                        padding: const EdgeInsets.symmetric(horizontal: 18),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(15),
                        ),
                      ),
                      onPressed: () {
                        HapticFeedback.selectionClick();
                        Navigator.of(context).pop();
                      },
                      child: Text(
                        'Got it',
                        style: TextStyle(
                          color: p.textSecondary,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: SizedBox(
                      height: 48,
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: p.accent,
                          foregroundColor: p.onAccent,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(15),
                          ),
                        ),
                        onPressed: () async {
                          HapticFeedback.lightImpact();
                          final pinned = await HomeWidgetService.instance
                              .requestPinAndroidWidget(multiHabit: isMulti);
                          if (!context.mounted) return;
                          Navigator.of(context).pop();
                          if (pinned) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  isMulti
                                      ? 'Confirm on the system prompt to pin your Multi-Habit widget.'
                                      : 'Confirm on the system prompt to pin your Habit Grid widget.',
                                ),
                              ),
                            );
                          }
                        },
                        icon: const Icon(Icons.push_pin_rounded, size: 17),
                        label: Text(
                          isMulti ? 'Pin Multi-Habit' : 'Pin Widget Now',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              )
            else
              SizedBox(
                width: double.infinity,
                height: 50,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: p.accent,
                    foregroundColor: p.onAccent,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  onPressed: () {
                    HapticFeedback.lightImpact();
                    Navigator.of(context).pop();
                  },
                  child: const Text(
                    'Got it',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
