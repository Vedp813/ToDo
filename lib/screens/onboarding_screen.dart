import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../state/habit_store.dart';
import '../theme/app_theme.dart';
import '../theme/habit_catalog.dart';
import '../widgets/ambient_canvas.dart';
import '../widgets/to_done_wordmark.dart';

/// Calm, zero-friction 2-step onboarding inspired by our Bhagavad Gita app:
/// Step 1: Atmospheric hero hook + live theme toggle
/// Step 2: Pick starter habits (or Start Blank) -> straight into your daily sanctuary (no account nag!)
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _pageCtrl = PageController();
  int _step = 0;

  final Set<String> _selectedIds = {'tpl_workout', 'tpl_water', 'tpl_read'};
  bool _saving = false;

  @override
  void dispose() {
    _pageCtrl.dispose();
    super.dispose();
  }

  Future<void> _finish({bool skipTemplates = false}) async {
    if (_saving) return;
    setState(() => _saving = true);
    final store = HabitStoreScope.of(context);
    final chosen = skipTemplates
        ? const <StarterHabitTemplate>[]
        : HabitCatalog.starterTemplates
            .where((t) => _selectedIds.contains(t.id))
            .toList();
    HapticFeedback.mediumImpact();
    await store.completeOnboarding(chosen);
  }

  void _next() {
    HapticFeedback.lightImpact();
    if (_step == 0) {
      _pageCtrl.nextPage(
        duration: const Duration(milliseconds: 340),
        curve: Curves.easeOutCubic,
      );
    } else {
      _finish();
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = HabitPalette.of(context);

    return Scaffold(
      body: AmbientCanvas(
        seed: _step + 2,
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 540),
              child: Column(
                children: [
                  // Clean minimal 2-step progress bar (theme selection lives solely in Settings)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(22, 12, 22, 6),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            for (var i = 0; i < 2; i++) ...[
                              Expanded(
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 260),
                                  height: 3.5,
                                  decoration: BoxDecoration(
                                    color: i <= _step
                                        ? p.accent
                                        : p.border.withValues(alpha: 0.7),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                ),
                              ),
                              if (i < 1) const SizedBox(width: 8),
                            ],
                          ],
                        ),
                        if (_step > 0) ...[
                          const SizedBox(height: 10),
                          SizedBox(
                            width: double.infinity,
                            child: Wrap(
                              alignment: WrapAlignment.spaceBetween,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              spacing: 8,
                              runSpacing: 4,
                              children: [
                              GestureDetector(
                                onTap: () {
                                  HapticFeedback.selectionClick();
                                  _pageCtrl.previousPage(
                                    duration: const Duration(milliseconds: 280),
                                    curve: Curves.easeOutCubic,
                                  );
                                },
                                child: Padding(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 4),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.arrow_back_ios_new_rounded,
                                        size: 13,
                                        color: p.textSecondary,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        'Back',
                                        style: TextStyle(
                                          color: p.textSecondary,
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              TextButton(
                                style: TextButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 4,
                                  ),
                                  minimumSize: Size.zero,
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                ),
                                onPressed: _saving
                                    ? null
                                    : () => _finish(skipTemplates: true),
                                child: Text(
                                  'Start Blank',
                                  style: TextStyle(
                                    color: p.textSecondary,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),

                  Expanded(
                    child: PageView(
                      controller: _pageCtrl,
                      onPageChanged: (i) => setState(() => _step = i),
                      children: [
                        _buildWelcomePage(p),
                        _buildPickerPage(p),
                      ],
                    ),
                  ),

                  // Bottom primary thumb-zone CTA
                  Padding(
                    padding: const EdgeInsets.fromLTRB(22, 8, 22, 18),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        minWidth: double.infinity,
                        minHeight: 54,
                      ),
                      child: FilledButton(
                        onPressed: _saving ? null : _next,
                        style: FilledButton.styleFrom(
                          backgroundColor: p.accent,
                          foregroundColor: p.onAccent,
                          padding: const EdgeInsets.symmetric(
                            vertical: 14,
                            horizontal: 16,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                          ),
                        ),
                        child: Text(
                          _step == 0
                              ? 'Get Started'
                              : (_selectedIds.isEmpty
                                  ? 'Start Blank'
                                  : 'Continue with ${_selectedIds.length} ${_selectedIds.length == 1 ? 'Habit' : 'Habits'}'),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.2,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildWelcomePage(HabitPalette p) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 12),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight:
                  (constraints.maxHeight - 24).clamp(0.0, double.infinity),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // Radiant visual Habit Tile Mosaic emblem
                _HeroHabitMosaic(palette: p),
                const SizedBox(height: 24),
                const ToDoneWordmark(fontSize: 22),
                const SizedBox(height: 12),
                Text(
                  'Small daily wins,\none tile at a time.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: p.textPrimary,
                    fontSize: 31,
                    height: 1.16,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.6,
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  'Check off your daily habits in a single tap, watch your visual streak grids glow, and get gentle smart nudges — offline-first and private by default.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: p.textSecondary,
                    fontSize: 15,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 26),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    _FeatureChip(
                      icon: Icons.touch_app_rounded,
                      label: '1-Tap Check-In',
                      palette: p,
                    ),
                    _FeatureChip(
                      icon: Icons.auto_awesome_rounded,
                      label: 'Smart Nudges',
                      palette: p,
                    ),
                    _FeatureChip(
                      icon: Icons.widgets_rounded,
                      label: 'Home Widget',
                      palette: p,
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildPickerPage(HabitPalette p) {
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final useSingleColumn = textScale > 1.35;
    final cardExtent = useSingleColumn
        ? (96.0 * textScale.clamp(1.0, 1.75))
        : (116.0 * textScale.clamp(1.0, 1.35));

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 8),
          Text(
            'Pick your first habits',
            style: TextStyle(
              color: p.textPrimary,
              fontSize: 26,
              height: 1.2,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Start simple with 2 or 3 daily rituals. You can edit or add more anytime.',
            style: TextStyle(
              color: p.textSecondary,
              fontSize: 13.5,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 16),
          Expanded(
            child: GridView.builder(
              physics: const BouncingScrollPhysics(),
              itemCount: HabitCatalog.starterTemplates.length,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: useSingleColumn ? 1 : 2,
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                mainAxisExtent: cardExtent,
              ),
              itemBuilder: (context, idx) {
                final tpl = HabitCatalog.starterTemplates[idx];
                final selected = _selectedIds.contains(tpl.id);
                final accent = HabitCatalog.parseColor(tpl.colorHex);
                final icon = HabitCatalog.iconFor(tpl.icon);

                return GestureDetector(
                  onTap: () {
                    HapticFeedback.selectionClick();
                    setState(() {
                      if (selected) {
                        _selectedIds.remove(tpl.id);
                      } else {
                        _selectedIds.add(tpl.id);
                      }
                    });
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: selected
                          ? accent.withValues(alpha: 0.16)
                          : p.card,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: selected ? accent : p.border,
                        width: selected ? 1.7 : 1.0,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 34,
                              height: 34,
                              decoration: BoxDecoration(
                                color: accent.withValues(alpha: 0.18),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Icon(icon, color: accent, size: 18),
                            ),
                            const Spacer(),
                            Icon(
                              selected
                                  ? Icons.check_circle_rounded
                                  : Icons.circle_outlined,
                              color: selected ? accent : p.textMuted,
                              size: 20,
                            ),
                          ],
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              tpl.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: p.textPrimary,
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              tpl.description,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: p.textMuted,
                                fontSize: 11.5,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroHabitMosaic extends StatelessWidget {
  final HabitPalette palette;

  const _HeroHabitMosaic({required this.palette});

  static const _pattern = [
    [0.0, 0.35, 1.0, 1.0, 0.65, 1.0, 1.0],
    [0.35, 1.0, 1.0, 0.0, 1.0, 1.0, 1.0],
    [0.0, 0.65, 1.0, 1.0, 1.0, 0.4, 1.0],
    [1.0, 1.0, 0.4, 1.0, 1.0, 1.0, 1.0],
  ];

  @override
  Widget build(BuildContext context) {
    const colors = [
      Color(0xFF8B5CF6),
      Color(0xFF38BDF8),
      Color(0xFF10B981),
      Color(0xFFF43F5E),
    ];

    return Container(
      width: 236,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: palette.card,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(
          color: palette.accent.withValues(alpha: 0.4),
          width: 1.3,
        ),
        boxShadow: [
          BoxShadow(
            color: palette.accent.withValues(alpha: palette.isDark ? 0.20 : 0.12),
            blurRadius: 32,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: palette.accentSoft,
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(
                  Icons.local_fire_department_rounded,
                  color: palette.accent,
                  size: 16,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '14d streak',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: palette.textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  color: palette.accent,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  Icons.check_rounded,
                  color: palette.onAccent,
                  size: 15,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Column(
            children: List.generate(_pattern.length, (r) {
              final row = _pattern[r];
              final rowColor = colors[r % colors.length];
              final emptyTint = Color.lerp(
                palette.tileEmpty,
                rowColor,
                palette.isDark ? 0.16 : 0.12,
              )!;
              return Padding(
                padding: EdgeInsets.only(bottom: r == _pattern.length - 1 ? 0 : 6),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: List.generate(row.length, (c) {
                    final v = row[c];
                    return Container(
                      width: 19,
                      height: 19,
                      decoration: BoxDecoration(
                        color: v <= 0
                            ? emptyTint
                            : rowColor.withValues(alpha: v),
                        borderRadius: BorderRadius.circular(5.5),
                      ),
                    );
                  }),
                ),
              );
            }),
          ),
        ],
      ),
    );
  }
}

class _FeatureChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final HabitPalette palette;

  const _FeatureChip({
    required this.icon,
    required this.label,
    required this.palette,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: palette.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: palette.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: palette.accent),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              style: TextStyle(
                color: palette.textPrimary,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
