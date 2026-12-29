import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../state/habit_store.dart';
import '../theme/app_theme.dart';

/// Responsive 5-theme visual swatch selector displayed in Settings -> Appearance.
/// Renders a crisp 2-column grid at standard font scale and automatically stacks
/// into full-width accessible cards when `textScaleFactor > 1.2`, ensuring labels
/// like "HabitKit Dark" and "Midnight Violet" are 100% visible and never clipped.
class ThemePresetSwatchStrip extends StatelessWidget {
  final HabitStore store;

  const ThemePresetSwatchStrip({super.key, required this.store});

  @override
  Widget build(BuildContext context) {
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final stackVertically = textScale > 1.2;

    return LayoutBuilder(
      key: const ValueKey('theme_preset_strip'),
      builder: (context, constraints) {
        const spacing = 10.0;
        final useSingleColumn = stackVertically || constraints.maxWidth < 260;
        final cardWidth = useSingleColumn
            ? constraints.maxWidth
            : (constraints.maxWidth - spacing) / 2;

        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: TodoThemePreset.values.map((preset) {
            final swatch = HabitPalette.forPreset(preset);
            final selected = store.themePreset == preset &&
                store.themeMode != ThemeMode.system;

            return Semantics(
              button: true,
              selected: selected,
              label: '${preset.label} theme',
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  HapticFeedback.selectionClick();
                  store.setThemePreset(preset);
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: cardWidth,
                  constraints: BoxConstraints(
                    minHeight: useSingleColumn ? 54 : 64,
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [swatch.bgTop, swatch.bgMiddle],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: selected ? swatch.accent : swatch.border,
                      width: selected ? 2.0 : 1.0,
                    ),
                  ),
                  child: useSingleColumn
                      ? Row(
                          children: [
                            Container(
                              width: 16,
                              height: 16,
                              decoration: BoxDecoration(
                                color: swatch.accent,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                preset.label,
                                style: TextStyle(
                                  color: swatch.textPrimary,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            if (selected)
                              Icon(
                                Icons.check_circle_rounded,
                                size: 18,
                                color: swatch.accent,
                              ),
                          ],
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Container(
                                  width: 14,
                                  height: 14,
                                  decoration: BoxDecoration(
                                    color: swatch.accent,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                if (selected)
                                  Icon(
                                    Icons.check_circle_rounded,
                                    size: 16,
                                    color: swatch.accent,
                                  ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              preset.label,
                              style: TextStyle(
                                color: swatch.textPrimary,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                ),
              ),
            );
          }).toList(),
        );
      },
    );
  }
}
