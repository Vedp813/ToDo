import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Lightweight custom-painted confetti celebration burst triggered when unlocking a Perfect Day.
class CelebrationOverlay extends StatefulWidget {
  final int triggerCount;
  final Widget child;

  const CelebrationOverlay({
    super.key,
    required this.triggerCount,
    required this.child,
  });

  @override
  State<CelebrationOverlay> createState() => _CelebrationOverlayState();
}

class _CelebrationOverlayState extends State<CelebrationOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  List<_Particle> _particles = const [];

  static const _colors = [
    Color(0xFFFF6B4A),
    Color(0xFF22C58B),
    Color(0xFFF5A623),
    Color(0xFF38BDF8),
    Color(0xFFF45B84),
    Color(0xFFFAF6F0),
  ];

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    );
  }

  @override
  void didUpdateWidget(covariant CelebrationOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.triggerCount > oldWidget.triggerCount) {
      if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) return;
      _fire();
    }
  }

  void _fire() {
    final rng = math.Random();
    _particles = List.generate(48, (i) {
      return _Particle(
        x: 0.1 + rng.nextDouble() * 0.8,
        vx: (rng.nextDouble() - 0.5) * 0.35,
        vy: 0.25 + rng.nextDouble() * 0.65,
        size: 5 + rng.nextDouble() * 5,
        rotation: rng.nextDouble() * math.pi * 2,
        spin: (rng.nextDouble() - 0.5) * 8,
        color: _colors[i % _colors.length],
        isCircle: i % 3 == 0,
      );
    });
    _ctrl.forward(from: 0.0);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        widget.child,
        Positioned.fill(
          child: IgnorePointer(
            child: AnimatedBuilder(
              animation: _ctrl,
              builder: (context, _) {
                if (!_ctrl.isAnimating) return const SizedBox.shrink();
                return CustomPaint(
                  painter: _ConfettiPainter(
                    progress: _ctrl.value,
                    particles: _particles,
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

class _Particle {
  final double x;
  final double vx;
  final double vy;
  final double size;
  final double rotation;
  final double spin;
  final Color color;
  final bool isCircle;

  const _Particle({
    required this.x,
    required this.vx,
    required this.vy,
    required this.size,
    required this.rotation,
    required this.spin,
    required this.color,
    required this.isCircle,
  });
}

class _ConfettiPainter extends CustomPainter {
  final double progress;
  final List<_Particle> particles;

  _ConfettiPainter({required this.progress, required this.particles});

  @override
  void paint(Canvas canvas, Size size) {
    final fade = (1.0 - ((progress - 0.65) / 0.35).clamp(0.0, 1.0));
    final paint = Paint()..style = PaintingStyle.fill;

    for (final p in particles) {
      final px = (p.x + p.vx * progress) * size.width;
      final py = (-0.04 + p.vy * progress + 0.32 * progress * progress) * size.height;
      paint.color = p.color.withValues(alpha: fade);

      canvas.save();
      canvas.translate(px, py);
      canvas.rotate(p.rotation + p.spin * progress);
      if (p.isCircle) {
        canvas.drawCircle(Offset.zero, p.size * 0.45, paint);
      } else {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset.zero, width: p.size, height: p.size * 0.58),
            const Radius.circular(2),
          ),
          paint,
        );
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _ConfettiPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
