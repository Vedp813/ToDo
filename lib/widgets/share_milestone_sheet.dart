import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../models/habit.dart';
import '../theme/app_theme.dart';
import 'habit_heatmap_grid.dart';
import 'habit_icon.dart';
import 'to_done_wordmark.dart';

enum ShareCardTheme { obsidian, ember, cream }

/// Shareable Milestone Progress Card modal.
/// Renders a crisp 3x PNG snapshot and opens the native iOS/Android Share Sheet.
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
  bool _sharing = false;

  String _summaryText() {
    final h = widget.habit;
    final streak = h.currentStreak();
    final best = h.bestStreak();
    final total = h.totalCompletions();
    final rate = h.completionRate30d().toStringAsFixed(0);
    return '${h.name} — ${streak}d ${h.isQuit ? 'clean streak' : 'streak'} | '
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
        final file = File('${dir.path}/todone_${safeName}_milestone.png');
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
    final h = widget.habit;
    final accent = h.color;
    final streak = h.currentStreak();
    final best = h.bestStreak();
    final total = h.totalCompletions();
    final rate = h.completionRate30d().round();

    final isLightCard = _cardTheme == ShareCardTheme.cream;
    final cardBg = _cardTheme == ShareCardTheme.obsidian
        ? const Color(0xFF141210)
        : isLightCard
            ? const Color(0xFFFAF7F2)
            : const Color(0xFF1A1412);
    final cardText = isLightCard ? const Color(0xFF1C1917) : const Color(0xFFFAF6F0);
    final cardSub = isLightCard ? const Color(0xFF6B635B) : const Color(0xFFAFA59A);
    final emptyTile = isLightCard
        ? const Color(0xFFE7DFD4)
        : Colors.white.withValues(alpha: 0.08);

    return Container(
      decoration: BoxDecoration(
        color: palette.bgMiddle,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border.all(color: palette.border),
      ),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
      child: SingleChildScrollView(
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
            const SizedBox(height: 14),
            Text(
              'Share Milestone Card',
              style: TextStyle(
                color: palette.textPrimary,
                fontSize: 19,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 14),

            // Shareable Snapshot Card
            RepaintBoundary(
              key: _cardKey,
              child: Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: cardBg,
                  gradient: _cardTheme == ShareCardTheme.ember
                      ? LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            accent.withValues(alpha: 0.36),
                            const Color(0xFF1C1714),
                            const Color(0xFF100E0C),
                          ],
                        )
                      : null,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: isLightCard
                        ? const Color(0xFFE4DBD0)
                        : accent.withValues(alpha: 0.34),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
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
                            child: HabitIconGlyph.forHabit(h, size: 22),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                h.name,
                                style: TextStyle(
                                  color: cardText,
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              Text(
                                h.description.isNotEmpty
                                    ? h.description
                                    : h.formattedGoalSummary(),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(color: cardSub, fontSize: 12),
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
                            color: accent.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.local_fire_department_rounded,
                                  color: accent, size: 15),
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
                    const SizedBox(height: 16),
                    HabitHeatmapGrid(
                      habit: h,
                      weeks: 18,
                      tileSize: 12.2,
                      spacing: 3.4,
                      showMonthLabels: true,
                      emptyTileOverride: emptyTile,
                      labelColorOverride: cardSub,
                    ),
                    const SizedBox(height: 16),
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
                    const SizedBox(height: 12),
                    Align(
                      alignment: Alignment.centerRight,
                      child: ToDoneWordmark(
                        fontSize: 11,
                        textColor: cardSub,
                        accentColor: accent,
                        strikeColor: accent,
                        letterSpacing: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 16),

            // Card Theme Selector
            Row(
              children: [
                _ThemePill(
                  label: 'Obsidian',
                  selected: _cardTheme == ShareCardTheme.obsidian,
                  accent: accent,
                  onTap: () => setState(() => _cardTheme = ShareCardTheme.obsidian),
                ),
                const SizedBox(width: 8),
                _ThemePill(
                  label: 'Ember Glow',
                  selected: _cardTheme == ShareCardTheme.ember,
                  accent: accent,
                  onTap: () => setState(() => _cardTheme = ShareCardTheme.ember),
                ),
                const SizedBox(width: 8),
                _ThemePill(
                  label: 'Warm Cream',
                  selected: _cardTheme == ShareCardTheme.cream,
                  accent: accent,
                  onTap: () => setState(() => _cardTheme = ShareCardTheme.cream),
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
            fontSize: 16,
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
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? accent.withValues(alpha: 0.16) : palette.cardElevated,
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
      ),
    );
  }
}
