import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// Renders the exact hand-lettered ~~TO-DO~~NE brand wordmark extracted from Logo.jpeg,
/// seamlessly tinted to match Dark Mode, Light Mode, or Share Card themes.
class ToDoneWordmark extends StatelessWidget {
  final double fontSize;
  final Color? textColor;
  final Color? accentColor;
  final Color? strikeColor;
  final FontWeight fontWeight;
  final double letterSpacing;

  const ToDoneWordmark({
    super.key,
    this.fontSize = 26,
    this.textColor,
    this.accentColor,
    this.strikeColor,
    this.fontWeight = FontWeight.w700,
    this.letterSpacing = 0.8,
  });

  @override
  Widget build(BuildContext context) {
    final palette = HabitPalette.of(context);
    final tint = textColor ?? palette.textPrimary;

    return Semantics(
      label: 'To-Done',
      child: Image.asset(
        'assets/wordmark.png',
        height: fontSize * 0.92,
        fit: BoxFit.contain,
        color: tint,
        colorBlendMode: BlendMode.srcIn,
        filterQuality: FilterQuality.high,
        errorBuilder: (_, _, _) => Text(
          'TO-DONE',
          style: TextStyle(
            color: tint,
            fontSize: fontSize,
            fontWeight: fontWeight,
            letterSpacing: letterSpacing,
          ),
        ),
      ),
    );
  }
}
