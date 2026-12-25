import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// Ultra-clean modern HabitKit canvas: deep neutral slate/OLED backdrop with
/// zero distracting watermarks so colorful habit tile grids stand out sharply.
class AmbientCanvas extends StatelessWidget {
  final Widget child;
  final int seed;

  const AmbientCanvas({
    super.key,
    required this.child,
    this.seed = 2,
  });

  @override
  Widget build(BuildContext context) {
    final palette = HabitPalette.of(context);
    final isOled = palette.preset == TodoThemePreset.pureOled;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
      decoration: BoxDecoration(
        color: isOled ? Colors.black : null,
        gradient: isOled
            ? null
            : LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [palette.bgTop, palette.bgMiddle, palette.bgBottom],
                stops: const [0.0, 0.5, 1.0],
              ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (!isOled)
            IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: const Alignment(0.0, -0.85),
                    radius: 1.15,
                    colors: [
                      palette.auraColor.withValues(
                        alpha: palette.isDark ? 0.06 : 0.04,
                      ),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
          child,
        ],
      ),
    );
  }
}
