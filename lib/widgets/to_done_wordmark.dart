import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// Pure transparent vector wordmark rendering `~~TO-DO~~NE` with zero bitmap
/// background box, crisp scalable geometry at any DPI/3x PNG export, and dynamic
/// per-theme tinting.
class ToDoneWordmark extends StatelessWidget {
  final double fontSize;
  final Color? textColor;
  final Color? accentColor;
  final Color? strikeColor;
  final FontWeight fontWeight;
  final double letterSpacing;

  const ToDoneWordmark({
    super.key,
    this.fontSize = 24,
    this.textColor,
    this.accentColor,
    this.strikeColor,
    this.fontWeight = FontWeight.w900,
    this.letterSpacing = 1.2,
  });

  @override
  Widget build(BuildContext context) {
    final palette = HabitPalette.of(context);
    final primary = textColor ?? palette.textPrimary;
    final accent = accentColor ?? palette.accent;
    final strike = strikeColor ?? accent;

    final baseStyle = TextStyle(
      fontSize: fontSize,
      fontWeight: fontWeight,
      letterSpacing: letterSpacing,
      height: 1.08,
    );

    return Semantics(
      label: 'To-Done',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Stack(
            alignment: Alignment.center,
            children: [
              Padding(
                padding: EdgeInsets.symmetric(horizontal: fontSize * 0.04),
                child: Text(
                  'TO-DO',
                  style: baseStyle.copyWith(
                    color: primary.withValues(alpha: 0.62),
                  ),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                child: CustomPaint(
                  size: Size(double.infinity, fontSize * 0.16),
                  painter: _StrikeLinePainter(
                    color: strike,
                    thickness: (fontSize * 0.115).clamp(1.6, 4.2),
                  ),
                ),
              ),
            ],
          ),
          Text(
            'NE',
            style: baseStyle.copyWith(
              color: accent,
            ),
          ),
        ],
      ),
    );
  }
}

class _StrikeLinePainter extends CustomPainter {
  final Color color;
  final double thickness;

  const _StrikeLinePainter({
    required this.color,
    required this.thickness,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = thickness
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    final y = size.height / 2;
    canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
  }

  @override
  bool shouldRepaint(covariant _StrikeLinePainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.thickness != thickness;
}
