import 'package:flutter/material.dart';
import '../models/habit.dart';
import '../theme/habit_catalog.dart';

/// Renders either a custom emoji (`emoji:🔥`) or a vector Material icon for a habit.
class HabitIconGlyph extends StatelessWidget {
  final String iconKey;
  final Color color;
  final double size;

  const HabitIconGlyph({
    super.key,
    required this.iconKey,
    required this.color,
    this.size = 20,
  });

  factory HabitIconGlyph.forHabit(Habit habit, {Key? key, double size = 20}) {
    return HabitIconGlyph(
      key: key,
      iconKey: habit.icon,
      color: habit.color,
      size: size,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (iconKey.startsWith('emoji:') && iconKey.length > 6) {
      final glyph = iconKey.substring(6);
      return Text(
        glyph,
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: size * 0.96,
          height: 1.05,
        ),
      );
    }
    return Icon(HabitCatalog.iconFor(iconKey), color: color, size: size);
  }
}
