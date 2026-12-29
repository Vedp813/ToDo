import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../models/habit.dart';
import '../state/habit_store.dart';
import '../theme/app_theme.dart';
import 'habit_charts.dart';
import 'habit_heatmap_grid.dart';
import 'habit_icon.dart';
import 'to_done_wordmark.dart';

enum ShareCardTheme { obsidian, ember, cream, violet }

enum ShareCardFormat { square, story, yearInPixels }

/// Viral Share Studio modal exporting crisp 3x PNG snapshots in:
/// - `1:1 Square` Milestone Card
/// - `9:16 Story` Vertical Card (Instagram / WhatsApp Status / X)
/// - `Year in Pixels` Multi-Habit Bento Poster
/// Uses our transparent vector `ToDoneWordmark` and collision-free month labels.
Future<void> showShareMilestoneSheet(BuildContext context, Habit habit) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    useSafeArea: true,
    constraints: const BoxConstraints(maxWidth: 540),
    builder: (_) => _ShareMilestoneSheet(habit: habit),
  );
}

class _ShareMilestoneSheet extends StatefulWidget {
  final Habit habit;

  const _ShareMilestoneSheet({required this.habit});

  @override
  State<_ShareMilestoneSheet> createState() => _ShareMilestoneSheetState();
}

class _ShareMilestoneSheetState extends State<_ShareMilestoneSheet> {
  final GlobalKey _cardKey = GlobalKey();
  ShareCardTheme _cardTheme = ShareCardTheme.obsidian;
  ShareCardFormat _format = ShareCardFormat.square;
  bool _sharing = false;

  String _summaryText() {
    final h = widget.habit;
    final streak = h.currentStreak();
    final best = h.bestStreak();
    final total = h.totalCompletions();
    final rate = h.completionRate30d().toStringAsFixed(0);
    return '${h.name} — ${h.isQuit ? h.formattedCleanTimer() : '${streak}d streak'} | '
        'Best: ${best}d | Total: $total days | 30d consistency: $rate% (To-Done)';
  }

  Future<void> _sharePngCard() async {
    setState(() => _sharing = true);
    try {
      final box = context.findRenderObject() as RenderBox?;
      final origin = box != null
          ? box.localToGlobal(Offset.zero) & box.size
          : const Rect.fromLTWH(0, 0, 100, 100);

      final boundary =
          _cardKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) return;
      final image = await boundary.toImage(pixelRatio: 3.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) return;
      final bytes = byteData.buffer.asUint8List();

      HapticFeedback.mediumImpact();

      if (kIsWeb) {
        await SharePlus.instance.share(
          ShareParams(
            files: [
              XFile.fromData(
                bytes,
                mimeType: 'image/png',
                name: 'todone_milestone.png',
              ),
            ],
            text: _summaryText(),
            sharePositionOrigin: origin,
          ),
        );
      } else {
        final dir = await getTemporaryDirectory();
        final safeName = widget.habit.name
            .toLowerCase()
            .replaceAll(RegExp(r'[^a-z0-9]+'), '_');
        final file =
            File('${dir.path}/todone_${safeName}_${_format.name}.png');
        await file.writeAsBytes(bytes, flush: true);

        await SharePlus.instance.share(
          ShareParams(
            files: [XFile(file.path, mimeType: 'image/png')],
            text: _summaryText(),
            subject: '${widget.habit.name} Milestone · To-Done',
            sharePositionOrigin: origin,
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not open share sheet: $e')),
      );
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  Future<void> _copySummary() async {
    await Clipboard.setData(ClipboardData(text: _summaryText()));
    HapticFeedback.lightImpact();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Milestone summary copied to clipboard!')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = HabitPalette.of(context);
    final store = HabitStoreScope.of(context);
    final h = widget.habit;
    final accent = h.color;

    final isLightCard = _cardTheme == ShareCardTheme.cream;
    final cardBg = switch (_cardTheme) {
      ShareCardTheme.obsidian => const Color(0xFF0E1017),
      ShareCardTheme.ember => const Color(0xFF171315),
      ShareCardTheme.cream => const Color(0xFFFAF7F2),
      ShareCardTheme.violet => const Color(0xFF141129),
    };
    final cardText =
        isLightCard ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC);
    final cardSub =
        isLightCard ? const Color(0xFF64748B) : const Color(0xFF94A3B8);
    final emptyTile = isLightCard
        ? Color.lerp(const Color(0xFFE5EAF2), accent, 0.12)!
        : Color.lerp(const Color(0xFF1E2230), accent, 0.15)!;

    return Container(
      decoration: BoxDecoration(
        color: palette.bgMiddle,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border.all(color: palette.border),
      ),
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          12,
          20,
          MediaQuery.of(context).padding.bottom + 24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: palette.border,
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Share Milestone Card',
                    style: TextStyle(
                      color: palette.textPrimary,
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Close',
                  onPressed: () => Navigator.of(context).pop(),
                  icon: Icon(Icons.close_rounded, color: palette.textMuted),
                ),
              ],
            ),
            const SizedBox(height: 8),

            // Format Switcher: 1:1 Square | 9:16 Story | Year in Pixels
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: palette.card,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: palette.border),
              ),
              child: Row(
                children: [
                  _FormatTab(
                    label: '1:1 Square',
                    selected: _format == ShareCardFormat.square,
                    accent: accent,
                    onTap: () => setState(() => _format = ShareCardFormat.square),
                  ),
                  _FormatTab(
                    label: '9:16 Story',
                    selected: _format == ShareCardFormat.story,
                    accent: accent,
                    onTap: () => setState(() => _format = ShareCardFormat.story),
                  ),
                  _FormatTab(
                    label: 'Year in Pixels',
                    selected: _format == ShareCardFormat.yearInPixels,
                    accent: accent,
                    onTap: () =>
                        setState(() => _format = ShareCardFormat.yearInPixels),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 14),

            // Shareable Snapshot Canvas
            Center(
              child: RepaintBoundary(
                key: _cardKey,
                child: _buildShareCardCanvas(
                  store: store,
                  habit: h,
                  accent: accent,
                  cardBg: cardBg,
                  cardText: cardText,
                  cardSub: cardSub,
                  emptyTile: emptyTile,
                  isLightCard: isLightCard,
                ),
              ),
            ),

            const SizedBox(height: 14),

            // 4 Card Themes (Wrap prevents 1.55x font-scale clipping!)
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _ThemePill(
                  label: 'Obsidian',
                  selected: _cardTheme == ShareCardTheme.obsidian,
                  accent: accent,
                  onTap: () =>
                      setState(() => _cardTheme = ShareCardTheme.obsidian),
                ),
                _ThemePill(
                  label: 'Ember Glow',
                  selected: _cardTheme == ShareCardTheme.ember,
                  accent: accent,
                  onTap: () => setState(() => _cardTheme = ShareCardTheme.ember),
                ),
                _ThemePill(
                  label: 'Warm Cream',
                  selected: _cardTheme == ShareCardTheme.cream,
                  accent: accent,
                  onTap: () => setState(() => _cardTheme = ShareCardTheme.cream),
                ),
                _ThemePill(
                  label: 'Midnight Violet',
                  selected: _cardTheme == ShareCardTheme.violet,
                  accent: accent,
                  onTap: () =>
                      setState(() => _cardTheme = ShareCardTheme.violet),
                ),
              ],
            ),

            const SizedBox(height: 16),

            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      side: BorderSide(color: palette.border),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: _copySummary,
                    icon: const Icon(Icons.copy_rounded, size: 18),
                    label: const Text('Copy Text'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: accent,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: _sharing ? null : _sharePngCard,
                    icon: _sharing
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.ios_share_rounded, size: 18),
                    label: const Text(
                      'Share Image',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildShareCardCanvas({
    required HabitStore store,
    required Habit habit,
    required Color accent,
    required Color cardBg,
    required Color cardText,
    required Color cardSub,
    required Color emptyTile,
    required bool isLightCard,
  }) {
    final streak = habit.currentStreak();
    final best = habit.bestStreak();
    final total = habit.totalCompletions();
    final rate = habit.completionRate30d().round();

    Gradient? bgGradient;
    if (_cardTheme == ShareCardTheme.ember) {
      bgGradient = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          accent.withValues(alpha: 0.34),
          const Color(0xFF171318),
          const Color(0xFF0C0E14),
        ],
      );
    } else if (_cardTheme == ShareCardTheme.violet) {
      bgGradient = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Color(0xFF231A48),
          Color(0xFF131026),
          Color(0xFF090814),
        ],
      );
    }

    if (_format == ShareCardFormat.yearInPixels) {
      final all = store.allActiveHabits;
      final topHabits = all.take(4).toList();
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: cardBg,
          gradient: bgGradient,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: isLightCard
                ? const Color(0xFFE2E8F0)
                : accent.withValues(alpha: 0.38),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Year in Pixels',
                        style: TextStyle(
                          color: cardText,
                          fontSize: 19,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      Text(
                        '${store.totalCompletionsAllHabits} total daily wins · Best ${store.overallBestStreak}d streak',
                        style: TextStyle(color: cardSub, fontSize: 11.5),
                      ),
                    ],
                  ),
                ),
                ToDoneWordmark(
                  fontSize: 12,
                  textColor: cardText,
                  accentColor: accent,
                  strikeColor: accent,
                ),
              ],
            ),
            const SizedBox(height: 14),
            CombinedActivityHeatmap(
              habits: all.isNotEmpty ? all : [habit],
              weeks: 22,
              weekStartDay: store.weekStartDay,
              scrollable: false,
            ),
            if (topHabits.isNotEmpty) ...[
              const SizedBox(height: 14),
              Wrap(
                spacing: 10,
                runSpacing: 6,
                children: topHabits.map((item) {
                  return Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: item.color,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 5),
                      Text(
                        '${item.name} (${item.currentStreak()}d)',
                        style: TextStyle(
                          color: cardSub,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  );
                }).toList(),
              ),
            ],
          ],
        ),
      );
    }

    final isStory = _format == ShareCardFormat.story;

    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: isStory ? 276 : 480),
      child: AspectRatio(
        aspectRatio: isStory ? (9 / 15.2) : 1.18,
        child: Container(
          padding: EdgeInsets.all(isStory ? 20 : 20),
          decoration: BoxDecoration(
            color: cardBg,
            gradient: bgGradient,
            borderRadius: BorderRadius.circular(26),
            border: Border.all(
              color: isLightCard
                  ? const Color(0xFFE2E8F0)
                  : accent.withValues(alpha: 0.36),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: Center(
                      child: HabitIconGlyph.forHabit(habit, size: 22),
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
                            color: cardText,
                            fontSize: isStory ? 16.5 : 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          habit.isQuit
                              ? habit.formattedCleanTimer()
                              : (habit.description.isNotEmpty
                                  ? habit.description
                                  : habit.formattedGoalSummary()),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: cardSub, fontSize: 11.5),
                        ),
                      ],
                    ),
                  ),
                  if (!isStory)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.local_fire_department_rounded,
                            color: accent,
                            size: 15,
                          ),
                          const SizedBox(width: 3),
                          Text(
                            '${streak}d',
                            style: TextStyle(
                              color: accent,
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
              if (isStory)
                Center(
                  child: Column(
                    children: [
                      Text(
                        habit.isQuit ? '${habit.cleanElapsed().inDays}d' : '${streak}d',
                        style: TextStyle(
                          color: accent,
                          fontSize: 40,
                          fontWeight: FontWeight.w900,
                          height: 1.0,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        habit.isQuit ? 'CLEAN STREAK' : 'ACTIVE STREAK',
                        style: TextStyle(
                          color: cardSub,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.2,
                        ),
                      ),
                    ],
                  ),
                ),
              Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: HabitHeatmapGrid(
                    habit: habit,
                    weeks: isStory ? 13 : 18,
                    tileSize: isStory ? 13.0 : 12.2,
                    spacing: 3.4,
                    scrollable: false,
                    showMonthLabels: true,
                    weekStartDay: store.weekStartDay,
                    emptyTileOverride: emptyTile,
                    labelColorOverride: cardSub,
                  ),
                ),
              ),
              Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _CardStat(
                        label: 'STREAK',
                        value: '${streak}d',
                        textColor: cardText,
                        subColor: cardSub,
                      ),
                      _CardStat(
                        label: 'BEST',
                        value: '${best}d',
                        textColor: cardText,
                        subColor: cardSub,
                      ),
                      _CardStat(
                        label: 'TOTAL',
                        value: '$total',
                        textColor: cardText,
                        subColor: cardSub,
                      ),
                      _CardStat(
                        label: '30D RATE',
                        value: '$rate%',
                        textColor: cardText,
                        subColor: cardSub,
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Align(
                    alignment: Alignment.centerRight,
                    child: ToDoneWordmark(
                      fontSize: 11.5,
                      textColor: cardText,
                      accentColor: accent,
                      strikeColor: accent,
                      letterSpacing: 1.3,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FormatTab extends StatelessWidget {
  final String label;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;

  const _FormatTab({
    required this.label,
    required this.selected,
    required this.accent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = HabitPalette.of(context);
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 6),
          decoration: BoxDecoration(
            color: selected ? accent : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: selected ? Colors.white : p.textSecondary,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}

class _CardStat extends StatelessWidget {
  final String label;
  final String value;
  final Color textColor;
  final Color subColor;

  const _CardStat({
    required this.label,
    required this.value,
    required this.textColor,
    required this.subColor,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: TextStyle(
            color: textColor,
            fontSize: 15.5,
            fontWeight: FontWeight.w800,
          ),
        ),
        Text(
          label,
          style: TextStyle(
            color: subColor,
            fontSize: 9.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.7,
          ),
        ),
      ],
    );
  }
}

class _ThemePill extends StatelessWidget {
  final String label;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;

  const _ThemePill({
    required this.label,
    required this.selected,
    required this.accent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final palette = HabitPalette.of(context);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: Container(
        constraints: const BoxConstraints(minHeight: 40),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
        decoration: BoxDecoration(
          color:
              selected ? accent.withValues(alpha: 0.16) : palette.cardElevated,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: selected ? accent : palette.border),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? accent : palette.textSecondary,
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}
