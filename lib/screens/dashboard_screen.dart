import 'dart:ui' show lerpDouble;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../models/habit.dart';
import '../state/habit_store.dart';
import '../theme/app_theme.dart';
import '../theme/habit_catalog.dart';
import '../widgets/ambient_canvas.dart';
import '../widgets/celebration_overlay.dart';
import '../widgets/habit_card.dart';
import '../widgets/habit_icon.dart';
import '../widgets/quick_log_sheet.dart';
import '../widgets/streak_sheet.dart';
import '../widgets/urge_rescue_sheet.dart';
import 'habit_detail_sheet.dart';
import 'habit_editor_sheet.dart';

/// Zero-clutter daily habit sanctuary with:
/// - 0ms-delay Reorder Habits drag handles (`enableDrag: false` + `ReorderableDragStartListener`)
/// - 1.55x–2.0x font-scale resilience & >=48dp touch targets
/// - Landscape 2-column responsive habit grid
/// - 136dp bottom scroll clearance above the floating dock
class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  void _openReorderSheet(BuildContext context, HabitStore store) {
    final p = HabitPalette.of(context);
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      enableDrag: false, // Prevents bottom-sheet recognizer from stealing handle drags!
      isScrollControlled: true,
      useSafeArea: true,
      constraints: const BoxConstraints(maxWidth: 540),
      builder: (_) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final ordered = store.allActiveHabits;
          return SafeArea(
            top: false,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(ctx).height * 0.74,
              ),
              child: Container(
                decoration: BoxDecoration(
                  color: p.bgMiddle,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(28),
                  ),
                  border: Border.all(color: p.border),
                ),
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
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
                          borderRadius: BorderRadius.circular(99),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Reorder Habits',
                            style: TextStyle(
                              color: p.textPrimary,
                              fontSize: 19,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Close',
                          onPressed: () => Navigator.of(ctx).pop(),
                          icon: Icon(Icons.close_rounded, color: p.textMuted),
                        ),
                      ],
                    ),
                    Text(
                      'Drag handles to arrange your daily focus order',
                      style: TextStyle(color: p.textMuted, fontSize: 12.5),
                    ),
                    const SizedBox(height: 12),
                    Flexible(
                      child: ReorderableListView.builder(
                        shrinkWrap: true,
                        buildDefaultDragHandles: false, // 0ms immediate drag!
                        itemCount: ordered.length,
                        proxyDecorator: (child, index, animation) =>
                            AnimatedBuilder(
                          animation: animation,
                          builder: (_, c) => Transform.scale(
                            scale: lerpDouble(1.0, 1.03, animation.value)!,
                            child: Material(
                              color: Colors.transparent,
                              elevation: 8,
                              borderRadius: BorderRadius.circular(16),
                              child: c,
                            ),
                          ),
                          child: child,
                        ),
                        onReorderStart: (_) => HapticFeedback.selectionClick(),
                        onReorder: (oldIndex, newIndex) async {
                          HapticFeedback.lightImpact();
                          await store.reorderActiveHabits(oldIndex, newIndex);
                          setModalState(() {});
                        },
                        itemBuilder: (_, idx) {
                          final h = ordered[idx];
                          return Container(
                            key: ValueKey(h.id),
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.only(left: 14, right: 4),
                            decoration: BoxDecoration(
                              color: p.card,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: p.border),
                            ),
                            child: Row(
                              children: [
                                HabitIconGlyph.forHabit(h, size: 20),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 14,
                                    ),
                                    child: Text(
                                      h.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: p.textPrimary,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ),
                                ReorderableDragStartListener(
                                  index: idx,
                                  child: Semantics(
                                    button: true,
                                    label: 'Drag to reorder ${h.name}',
                                    child: SizedBox(
                                      width: 48,
                                      height: 48,
                                      child: Icon(
                                        Icons.drag_handle_rounded,
                                        color: p.textSecondary,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = HabitStoreScope.of(context);
    final p = HabitPalette.of(context);
    final habits = store.activeHabits;
    final allActive = store.allActiveHabits;
    final today = DateTime.now();
    final size = MediaQuery.sizeOf(context);
    final isLandscapeWide = size.width > size.height && size.width >= 560;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final shouldShowCategoryBar =
        allActive.isNotEmpty || store.selectedCategory != 'All';

    return CelebrationOverlay(
      triggerCount: store.celebrationCounter,
      child: AmbientCanvas(
        seed: 2,
        child: SafeArea(
          bottom: false,
          child: Center(
            child: ConstrainedBox(
              constraints:
                  BoxConstraints(maxWidth: isLandscapeWide ? 980 : 680),
              child: RefreshIndicator(
                color: p.accent,
                onRefresh: () async {
                  if (store.isSignedIn) {
                    await store.syncNow(silent: true);
                  }
                },
                child: CustomScrollView(
                  physics: const AlwaysScrollableScrollPhysics(
                    parent: BouncingScrollPhysics(),
                  ),
                  slivers: [
                    // Focused Today Top Bar
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(
                          20,
                          isLandscapeWide ? 6 : 12,
                          20,
                          isLandscapeWide ? 8 : 12,
                        ),
                        child: Row(
                          children: [
                            _StreakFlamePill(
                              streak: store.overallCurrentStreak,
                              shields: store.totalAvailableShields,
                              palette: p,
                              onTap: () {
                                HapticFeedback.selectionClick();
                                showStreakSheet(context);
                              },
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Today',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: p.textPrimary,
                                      fontSize: 22,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: -0.5,
                                      height: 1.1,
                                    ),
                                  ),
                                  Text(
                                    DateFormat('EEE, MMM d').format(today),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: p.textMuted,
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (allActive.length > 1) ...[
                              _HeaderIconPill(
                                tooltip: 'Reorder Habits',
                                icon: Icons.swap_vert_rounded,
                                palette: p,
                                onTap: () => _openReorderSheet(context, store),
                              ),
                              const SizedBox(width: 4),
                            ],
                            Semantics(
                              button: true,
                              label: 'New Habit',
                              child: Tooltip(
                                message: 'New Habit',
                                child: GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onTap: () {
                                    HapticFeedback.lightImpact();
                                    showHabitEditorSheet(context);
                                  },
                                  child: ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      minWidth: 48,
                                      minHeight: 48,
                                    ),
                                    child: Center(
                                      child: Container(
                                        height: 38,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 14,
                                        ),
                                        decoration: BoxDecoration(
                                          color: p.accent,
                                          borderRadius:
                                              BorderRadius.circular(19),
                                          boxShadow: [
                                            BoxShadow(
                                              color: p.accent
                                                  .withValues(alpha: 0.28),
                                              blurRadius: 12,
                                              offset: const Offset(0, 4),
                                            ),
                                          ],
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              Icons.add_rounded,
                                              size: 18,
                                              color: p.onAccent,
                                            ),
                                            const SizedBox(width: 3),
                                            Text(
                                              'New',
                                              style: TextStyle(
                                                color: p.onAccent,
                                                fontSize: 13,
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
                        ),
                      ),
                    ),

                    // Intentional Rest Mode Banner (only when user turned on Rest/Travel Pause)
                    if (store.isGlobalRestModeActive)
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFF38BDF8)
                                  .withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: const Color(0xFF38BDF8)
                                    .withValues(alpha: 0.45),
                              ),
                            ),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.bedtime_outlined,
                                  size: 17,
                                  color: Color(0xFF38BDF8),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'Rest Mode active until ${store.globalPausedUntil} · Streaks protected',
                                    style: TextStyle(
                                      color: p.textPrimary,
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                TextButton(
                                  onPressed: () =>
                                      store.setGlobalRestMode(days: 0),
                                  child: const Text(
                                    'Resume',
                                    style: TextStyle(
                                      color: Color(0xFF38BDF8),
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),

                    // Top Daily Progress + Card Layout Switcher
                    if (allActive.isNotEmpty)
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                          child: _SlimMomentumBar(
                            completed: store.todayCompletedCount,
                            total: allActive.length,
                            currentLayout: store.layout,
                            onCycleLayout: (next) {
                              HapticFeedback.selectionClick();
                              store.setLayout(next);
                            },
                          ),
                        ),
                      ),

                    // Category Filter Chips (always shown by default; >=48dp touch height)
                    if (shouldShowCategoryBar) ...[
                      SliverToBoxAdapter(
                        child: SizedBox(
                          height: textScale > 1.25 ? 48 : 44,
                          child: ListView.separated(
                            key: const ValueKey('category_filter_strip'),
                            padding: const EdgeInsets.symmetric(horizontal: 20),
                            scrollDirection: Axis.horizontal,
                            itemCount: HabitCatalog.categories.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(width: 7),
                            itemBuilder: (context, idx) {
                              final cat = HabitCatalog.categories[idx];
                              final selected = store.selectedCategory == cat;
                              return Semantics(
                                button: true,
                                selected: selected,
                                label: 'Filter $cat',
                                child: GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onTap: () {
                                    HapticFeedback.selectionClick();
                                    store.setCategory(cat);
                                  },
                                  child: Center(
                                    child: AnimatedContainer(
                                      duration:
                                          const Duration(milliseconds: 160),
                                      constraints:
                                          const BoxConstraints(minHeight: 36),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                        vertical: 7,
                                      ),
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        color: selected ? p.accent : p.card,
                                        borderRadius: BorderRadius.circular(18),
                                        border: Border.all(
                                          color: selected ? p.accent : p.border,
                                        ),
                                      ),
                                      child: Text(
                                        cat,
                                        style: TextStyle(
                                          color: selected
                                              ? p.onAccent
                                              : p.textSecondary,
                                          fontSize: 12.2,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                      const SliverToBoxAdapter(child: SizedBox(height: 10)),
                    ],

                    // Habit Cards List / Grid (136dp bottom clearance + Landscape 2-column grid)
                    if (habits.isEmpty)
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: _EmptyHabitsState(
                          isFiltered: store.selectedCategory != 'All',
                          onResetFilter: () => store.setCategory('All'),
                          onCreateHabit: () => showHabitEditorSheet(context),
                        ),
                      )
                    else if (store.layout == DashboardLayout.compact)
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 136),
                        sliver: SliverGrid(
                          gridDelegate:
                              SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: isLandscapeWide ? 3 : 2,
                            mainAxisSpacing: 12,
                            crossAxisSpacing: 12,
                            childAspectRatio: textScale > 1.35
                                ? 0.68
                                : (textScale > 1.1 ? 0.76 : 0.85),
                          ),
                          delegate: SliverChildBuilderDelegate(
                            (context, idx) {
                              final h = habits[idx];
                              return CompactHabitCard(
                                habit: h,
                                weekStartDay: store.weekStartDay,
                                onTapCard: () =>
                                    showHabitDetailSheet(context, h.id),
                                onLongPressCard: () {
                                  HapticFeedback.mediumImpact();
                                  showQuickLogSheet(
                                    context: context,
                                    habit: h,
                                    date: DateTime.now(),
                                  );
                                },
                                onQuickAction: () => store.quickAction(h.id),
                                onOpenQuickLog: () => showQuickLogSheet(
                                  context: context,
                                  habit: h,
                                  date: DateTime.now(),
                                ),
                              );
                            },
                            childCount: habits.length,
                          ),
                        ),
                      )
                    else if (store.layout == DashboardLayout.weekly)
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 136),
                        sliver: isLandscapeWide
                            ? SliverGrid(
                                gridDelegate:
                                    const SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: 2,
                                  mainAxisSpacing: 12,
                                  crossAxisSpacing: 12,
                                  mainAxisExtent: 158,
                                ),
                                delegate: SliverChildBuilderDelegate(
                                  (context, idx) =>
                                      _buildWeeklyCard(context, store, habits[idx]),
                                  childCount: habits.length,
                                ),
                              )
                            : SliverList.separated(
                                itemCount: habits.length,
                                separatorBuilder: (_, _) =>
                                    const SizedBox(height: 12),
                                itemBuilder: (context, idx) =>
                                    _buildWeeklyCard(context, store, habits[idx]),
                              ),
                      )
                    else
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 136),
                        sliver: isLandscapeWide
                            ? SliverGrid(
                                gridDelegate:
                                    const SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: 2,
                                  mainAxisSpacing: 12,
                                  crossAxisSpacing: 12,
                                  mainAxisExtent: 214,
                                ),
                                delegate: SliverChildBuilderDelegate(
                                  (context, idx) => _buildClassicCard(
                                      context, store, habits[idx]),
                                  childCount: habits.length,
                                ),
                              )
                            : SliverList.separated(
                                itemCount: habits.length,
                                separatorBuilder: (_, _) =>
                                    const SizedBox(height: 12),
                                itemBuilder: (context, idx) =>
                                    _buildClassicCard(
                                        context, store, habits[idx]),
                              ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildWeeklyCard(
      BuildContext context, HabitStore store, Habit h) {
    return WeeklyHabitCard(
      habit: h,
      onTapCard: () => showHabitDetailSheet(context, h.id),
      onLongPressCard: () {
        HapticFeedback.mediumImpact();
        showQuickLogSheet(
          context: context,
          habit: h,
          date: DateTime.now(),
        );
      },
      onToggleDay: (day) => store.quickAction(h.id, date: day),
      onOpenDayLog: (day) => showQuickLogSheet(
        context: context,
        habit: h,
        date: day,
      ),
    );
  }

  Widget _buildClassicCard(
      BuildContext context, HabitStore store, Habit h) {
    return ClassicHabitCard(
      habit: h,
      weekStartDay: store.weekStartDay,
      onTapCard: () => showHabitDetailSheet(context, h.id),
      onLongPressCard: () {
        HapticFeedback.mediumImpact();
        showQuickLogSheet(
          context: context,
          habit: h,
          date: DateTime.now(),
        );
      },
      onQuickAction: () => store.quickAction(h.id),
      onOpenQuickLog: () => showQuickLogSheet(
        context: context,
        habit: h,
        date: DateTime.now(),
      ),
      onOpenUrgeRescue:
          h.isQuit ? () => showUrgeRescueSheet(context, h) : null,
    );
  }
}

class _StreakFlamePill extends StatelessWidget {
  final int streak;
  final int shields;
  final HabitPalette palette;
  final VoidCallback onTap;

  const _StreakFlamePill({
    required this.streak,
    required this.shields,
    required this.palette,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    const flameAmber = Color(0xFFF59E0B);
    return Semantics(
      button: true,
      label: 'Daily Rhythm, $streak day streak',
      child: Tooltip(
        message: 'Daily Rhythm',
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            child: Center(
              child: Container(
                height: 38,
                padding: const EdgeInsets.symmetric(horizontal: 11),
                decoration: BoxDecoration(
                  color: flameAmber.withValues(
                      alpha: palette.isDark ? 0.16 : 0.13),
                  borderRadius: BorderRadius.circular(19),
                  border: Border.all(
                    color: flameAmber.withValues(alpha: 0.45),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.local_fire_department_rounded,
                      size: 17,
                      color: flameAmber,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '$streak',
                      style: TextStyle(
                        color: palette.isDark
                            ? const Color(0xFFFDE68A)
                            : const Color(0xFFB45309),
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (shields > 0) ...[
                      const SizedBox(width: 4),
                      const Icon(
                        Icons.shield_rounded,
                        size: 13,
                        color: Color(0xFF38BDF8),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _HeaderIconPill extends StatelessWidget {
  final String tooltip;
  final IconData icon;
  final HabitPalette palette;
  final VoidCallback onTap;

  const _HeaderIconPill({
    required this.tooltip,
    required this.icon,
    required this.palette,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: tooltip,
      child: Tooltip(
        message: tooltip,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: SizedBox(
            width: 48,
            height: 48,
            child: Center(
              child: Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: palette.card,
                  shape: BoxShape.circle,
                  border: Border.all(color: palette.border),
                ),
                child: Icon(
                  icon,
                  size: 18,
                  color: palette.textSecondary,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SlimMomentumBar extends StatelessWidget {
  final int completed;
  final int total;
  final DashboardLayout currentLayout;
  final ValueChanged<DashboardLayout> onCycleLayout;

  const _SlimMomentumBar({
    required this.completed,
    required this.total,
    required this.currentLayout,
    required this.onCycleLayout,
  });

  @override
  Widget build(BuildContext context) {
    final p = HabitPalette.of(context);
    final ratio = total == 0 ? 0.0 : (completed / total).clamp(0.0, 1.0);
    final isPerfect = total > 0 && completed == total;
    final barColor = isPerfect ? p.success : p.accent;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);

    return AnimatedContainer(
      duration: const Duration(milliseconds: 260),
      padding: const EdgeInsets.fromLTRB(15, 10, 10, 11),
      decoration: BoxDecoration(
        color: isPerfect ? p.success.withValues(alpha: 0.14) : p.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isPerfect ? p.success.withValues(alpha: 0.5) : p.border,
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Icon(
                isPerfect
                    ? Icons.auto_awesome_rounded
                    : Icons.wb_sunny_outlined,
                size: 16,
                color: barColor,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  isPerfect
                      ? 'Perfect day unlocked! ($completed of $total)'
                      : '$completed of $total habits completed today',
                  maxLines: textScale > 1.15 ? 2 : 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: p.textPrimary,
                    fontSize: 13.0,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              _MiniLayoutPills(
                current: currentLayout,
                palette: p,
                onChanged: onCycleLayout,
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: ratio,
              minHeight: 4.5,
              backgroundColor: p.tileEmpty,
              valueColor: AlwaysStoppedAnimation<Color>(barColor),
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniLayoutPills extends StatelessWidget {
  final DashboardLayout current;
  final HabitPalette palette;
  final ValueChanged<DashboardLayout> onChanged;

  const _MiniLayoutPills({
    required this.current,
    required this.palette,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: palette.bgTop.withValues(alpha: palette.isDark ? 0.55 : 0.7),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: palette.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _btn(
            tooltip: 'Classic Grid',
            icon: Icons.view_agenda_rounded,
            selected: current == DashboardLayout.classic,
            onTap: () => onChanged(DashboardLayout.classic),
          ),
          _btn(
            tooltip: 'Weekly Strip',
            icon: Icons.calendar_view_week_rounded,
            selected: current == DashboardLayout.weekly,
            onTap: () => onChanged(DashboardLayout.weekly),
          ),
          _btn(
            tooltip: 'Compact Bento',
            icon: Icons.grid_view_rounded,
            selected: current == DashboardLayout.compact,
            onTap: () => onChanged(DashboardLayout.compact),
          ),
        ],
      ),
    );
  }

  Widget _btn({
    required String tooltip,
    required IconData icon,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return Semantics(
      button: true,
      selected: selected,
      label: tooltip,
      child: Tooltip(
        message: tooltip,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 44, minHeight: 40),
            child: Center(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                width: 34,
                height: 30,
                decoration: BoxDecoration(
                  color: selected ? palette.accentSoft : Colors.transparent,
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(
                  icon,
                  size: 16,
                  color: selected ? palette.accent : palette.textMuted,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _EmptyHabitsState extends StatelessWidget {
  final bool isFiltered;
  final VoidCallback onResetFilter;
  final VoidCallback onCreateHabit;

  const _EmptyHabitsState({
    required this.isFiltered,
    required this.onResetFilter,
    required this.onCreateHabit,
  });

  @override
  Widget build(BuildContext context) {
    final p = HabitPalette.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(36, 20, 36, 136),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 68,
              height: 68,
              decoration: BoxDecoration(
                color: p.accentSoft,
                borderRadius: BorderRadius.circular(22),
              ),
              child: Icon(
                isFiltered
                    ? Icons.filter_list_off_rounded
                    : Icons.grid_on_rounded,
                color: p.accent,
                size: 32,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              isFiltered
                  ? 'No habits in this category'
                  : 'Start your first grid',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: p.textPrimary,
                fontSize: 19,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              isFiltered
                  ? 'Switch back to All or add a new habit here.'
                  : 'One simple tap a day lights up a tile and builds momentum you can see.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: p.textSecondary,
                fontSize: 13.5,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: p.accent,
                foregroundColor: p.onAccent,
                padding: const EdgeInsets.symmetric(
                  horizontal: 22,
                  vertical: 14,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              onPressed: isFiltered ? onResetFilter : onCreateHabit,
              icon: Icon(
                isFiltered ? Icons.clear_all_rounded : Icons.add_rounded,
              ),
              label: Text(
                isFiltered ? 'Show All Habits' : 'Create Habit',
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
