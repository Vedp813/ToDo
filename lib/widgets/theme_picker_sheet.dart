import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../state/habit_store.dart';
import '../theme/app_theme.dart';

/// Horizontal 5-theme visual swatch strip displayed in Settings -> Appearance.
class ThemePresetSwatchStrip extends StatelessWidget {
  final HabitStore store;

  const ThemePresetSwatchStrip({super.key, required this.store});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 74,
      child: ListView.separated(
        key: const ValueKey('theme_preset_strip'),
        scrollDirection: Axis.horizontal,
        itemCount: TodoThemePreset.values.length,
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (context, index) {
          final preset = TodoThemePreset.values[index];
          final swatch = HabitPalette.forPreset(preset);
          final selected = store.themePreset == preset &&
              store.themeMode != ThemeMode.system;

          return GestureDetector(
            onTap: () {
              HapticFeedback.selectionClick();
              store.setThemePreset(preset);
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 120,
              padding: const EdgeInsets.all(10),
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
              child: Column(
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
                  Text(
                    preset.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: swatch.textPrimary,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
