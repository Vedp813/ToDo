import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/habit.dart';
import '../theme/app_theme.dart';
import 'habit_icon.dart';

/// 60-Second Guided Box-Breathing & Urge-Rescue Sheet for Quit Bad Habit cravings.
/// Pairs 4s Inhale · 4s Hold · 4s Exhale · 4s Hold visual & haptic guidance with
/// the user's personal Motivation Note so cravings pass safely in 60 seconds.
Future<void> showUrgeRescueSheet(BuildContext context, Habit habit) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    useSafeArea: true,
    constraints: const BoxConstraints(maxWidth: 520),
    builder: (_) => _UrgeRescueSheet(habit: habit),
  );
}

class _UrgeRescueSheet extends StatefulWidget {
  final Habit habit;

  const _UrgeRescueSheet({required this.habit});

  @override
  State<_UrgeRescueSheet> createState() => _UrgeRescueSheetState();
}

class _UrgeRescueSheetState extends State<_UrgeRescueSheet> {
  static const int _totalSeconds = 60;
  int _remainingSeconds = _totalSeconds;
  int _elapsedTicks = 0;
  Timer? _timer;
  bool _finished = false;

  static const _phases = [
    ('Inhale Slowly', 'Breathe in deeply through your nose (4s)'),
    ('Hold Gently', 'Feel the craving peak and soften (4s)'),
    ('Exhale Slowly', 'Release tension out through your mouth (4s)'),
    ('Rest Empty', 'You are in control of the next 60 seconds (4s)'),
  ];

  @override
  void initState() {
    super.initState();
    _startTimer();
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      setState(() {
        _elapsedTicks++;
        _remainingSeconds = (_totalSeconds - _elapsedTicks).clamp(0, _totalSeconds);
        if (_elapsedTicks % 4 == 0 && _remainingSeconds > 0) {
          HapticFeedback.selectionClick();
        }
        if (_remainingSeconds <= 0) {
          _finished = true;
          HapticFeedback.mediumImpact();
          t.cancel();
        }
      });
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = HabitPalette.of(context);
    final accent = widget.habit.color;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    final cycleIndex = (_elapsedTicks ~/ 4) % 4;
    final phaseProgress = (_elapsedTicks % 4) / 3.0;
    final phase = _phases[cycleIndex];

    double orbScale;
    if (reduceMotion || _finished) {
      orbScale = 1.0;
    } else if (cycleIndex == 0) {
      orbScale = 0.78 + 0.28 * phaseProgress;
    } else if (cycleIndex == 1) {
      orbScale = 1.06;
    } else if (cycleIndex == 2) {
      orbScale = 1.06 - 0.28 * phaseProgress;
    } else {
      orbScale = 0.78;
    }

    return Container(
      decoration: BoxDecoration(
        color: p.bgMiddle,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border.all(color: p.border),
      ),
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          22,
          12,
          22,
          MediaQuery.of(context).padding.bottom + 24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: p.textMuted.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(99),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Center(
                    child: HabitIconGlyph.forHabit(widget.habit, size: 20),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '60s Urge Rescue · ${widget.habit.name}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: p.textPrimary,
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        widget.habit.formattedCleanTimer(),
                        style: TextStyle(
                          color: accent,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Close',
                  onPressed: () => Navigator.of(context).pop(),
                  icon: Icon(Icons.close_rounded, color: p.textMuted),
                ),
              ],
            ),

            const SizedBox(height: 16),

            // Personal Motivation Note Card
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: accent.withValues(alpha: 0.35)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.auto_awesome_rounded, color: accent, size: 18),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      widget.habit.description.trim().isNotEmpty
                          ? '"${widget.habit.description.trim()}"'
                          : 'Most cravings peak and fade within 60–90 seconds. Ride this wave — your clean streak stays yours.',
                      style: TextStyle(
                        color: p.textPrimary,
                        fontSize: 13.5,
                        height: 1.4,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 26),

            // Guided Box-Breathing Orb
            SizedBox(
              height: 172,
              child: Center(
                child: AnimatedContainer(
                  duration: reduceMotion
                      ? Duration.zero
                      : const Duration(milliseconds: 950),
                  curve: Curves.easeInOut,
                  width: 148 * orbScale,
                  height: 148 * orbScale,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        accent.withValues(alpha: 0.42),
                        accent.withValues(alpha: 0.14),
                      ],
                    ),
                    border: Border.all(
                      color: accent.withValues(alpha: 0.78),
                      width: 2.2,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: accent.withValues(alpha: 0.25),
                        blurRadius: 28,
                      ),
                    ],
                  ),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _finished ? '✓' : '${_remainingSeconds}s',
                          style: TextStyle(
                            color: p.textPrimary,
                            fontSize: 28,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _finished ? 'Wave Passed!' : phase.$1,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: accent,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),

            const SizedBox(height: 12),
            Text(
              _finished
                  ? 'You rode out the urge and protected your clean timer!'
                  : phase.$2,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: p.textSecondary,
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
              ),
            ),

            const SizedBox(height: 22),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: _finished ? p.success : accent,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                onPressed: () {
                  HapticFeedback.lightImpact();
                  Navigator.of(context).pop();
                },
                icon: Icon(
                  _finished ? Icons.shield_rounded : Icons.check_rounded,
                  size: 19,
                ),
                label: Text(
                  _finished ? 'Craving Defeated — Stay Clean' : 'I Feel Steady Now',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
