import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// Ultra-clean modern HabitKit canvas: deep neutral slate/OLED backdrop with
/// zero idle CPU animations (0 fps idle) and Reduced Motion support.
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
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    final decoration = BoxDecoration(
      color: isOled ? Colors.black : null,
      gradient: isOled
          ? null
          : LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [palette.bgTop, palette.bgMiddle, palette.bgBottom],
              stops: const [0.0, 0.5, 1.0],
            ),
    );

    final inner = Stack(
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
    );

    if (reduceMotion) {
      return DecoratedBox(decoration: decoration, child: inner);
    }

    return AnimatedContainer(
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
      decoration: decoration,
      child: inner,
    );
  }
}
