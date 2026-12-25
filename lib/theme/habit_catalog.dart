import 'package:flutter/material.dart';
import '../models/habit.dart';

class HabitColorOption {
  final String name;
  final String hex;
  final Color color;

  const HabitColorOption(this.name, this.hex, this.color);
}

class HabitIconOption {
  final String key;
  final String label;
  final IconData icon;

  const HabitIconOption(this.key, this.label, this.icon);
}

class StarterHabitTemplate {
  final String id;
  final String name;
  final String description;
  final String icon;
  final String colorHex;
  final TrackingType trackingType;
  final HabitMode habitMode;
  final double targetValue;
  final String unit;
  final String category;
  final String? defaultReminder;

  const StarterHabitTemplate({
    required this.id,
    required this.name,
    required this.description,
    required this.icon,
    required this.colorHex,
    this.trackingType = TrackingType.boolean,
    this.habitMode = HabitMode.build,
    this.targetValue = 1,
    this.unit = '',
    required this.category,
    this.defaultReminder,
  });
}

class HabitCatalog {
  static const List<String> categories = [
    'All',
    'Health',
    'Fitness',
    'Mind',
    'Work',
    'Learning',
    'Quit',
    'General',
  ];

  static const List<String> editableCategories = [
    'Health',
    'Fitness',
    'Mind',
    'Work',
    'Learning',
    'Quit',
    'General',
  ];

  /// 16 vibrant HabitKit-inspired neon & pastel tile colors.
  static const List<HabitColorOption> colors = [
    HabitColorOption('Violet', '#8B5CF6', Color(0xFF8B5CF6)),
    HabitColorOption('Emerald', '#10B981', Color(0xFF10B981)),
    HabitColorOption('Sky', '#38BDF8', Color(0xFF38BDF8)),
    HabitColorOption('Coral', '#FF6B4A', Color(0xFFFF6B4A)),
    HabitColorOption('Amber', '#F59E0B', Color(0xFFF59E0B)),
    HabitColorOption('Rose', '#F43F5E', Color(0xFFF43F5E)),
    HabitColorOption('Cobalt', '#3B82F6', Color(0xFF3B82F6)),
    HabitColorOption('Teal', '#14B8A6', Color(0xFF14B8A6)),
    HabitColorOption('Lime', '#84CC16', Color(0xFF84CC16)),
    HabitColorOption('Orchid', '#E879F9', Color(0xFFE879F9)),
    HabitColorOption('Tangerine', '#FB923C', Color(0xFFFB923C)),
    HabitColorOption('Cyan', '#06B6D4', Color(0xFF06B6D4)),
    HabitColorOption('Crimson', '#EF4444', Color(0xFFEF4444)),
    HabitColorOption('Indigo', '#6366F1', Color(0xFF6366F1)),
    HabitColorOption('Gold', '#EAB308', Color(0xFFEAB308)),
    HabitColorOption('Slate', '#94A3B8', Color(0xFF94A3B8)),
  ];

  /// 32 clean icons covering every common habit & quit goal.
  static const List<HabitIconOption> icons = [
    HabitIconOption('bolt', 'Energy', Icons.bolt_rounded),
    HabitIconOption('fitness', 'Workout', Icons.fitness_center_rounded),
    HabitIconOption('run', 'Run', Icons.directions_run_rounded),
    HabitIconOption('water', 'Water', Icons.water_drop_rounded),
    HabitIconOption('book', 'Read', Icons.menu_book_rounded),
    HabitIconOption('meditate', 'Meditate', Icons.self_improvement_rounded),
    HabitIconOption('code', 'Code', Icons.code_rounded),
    HabitIconOption('sleep', 'Sleep', Icons.bedtime_rounded),
    HabitIconOption('journal', 'Journal', Icons.edit_note_rounded),
    HabitIconOption('walk', 'Walk', Icons.directions_walk_rounded),
    HabitIconOption('bike', 'Cycle', Icons.pedal_bike_rounded),
    HabitIconOption('heart', 'Health', Icons.favorite_rounded),
    HabitIconOption('apple', 'Nutrition', Icons.eco_rounded),
    HabitIconOption('coffee', 'Caffeine', Icons.local_cafe_rounded),
    HabitIconOption('pill', 'Vitamins', Icons.medication_rounded),
    HabitIconOption('music', 'Music', Icons.music_note_rounded),
    HabitIconOption('brush', 'Create', Icons.brush_rounded),
    HabitIconOption('language', 'Language', Icons.translate_rounded),
    HabitIconOption('money', 'Finance', Icons.savings_rounded),
    HabitIconOption('sun', 'Morning', Icons.wb_sunny_rounded),
    HabitIconOption('timer', 'Focus', Icons.timer_rounded),
    HabitIconOption('brain', 'Study', Icons.psychology_rounded),
    HabitIconOption('star', 'Goal', Icons.auto_awesome_rounded),
    HabitIconOption('check', 'Routine', Icons.check_circle_rounded),
    HabitIconOption('block', 'Quit', Icons.block_rounded),
    HabitIconOption('phone_off', 'Screen Free', Icons.phonelink_erase_rounded),
    HabitIconOption('smoke_free', 'Smoke Free', Icons.smoke_free_rounded),
    HabitIconOption('no_drinks', 'Alcohol Free', Icons.no_drinks_rounded),
    HabitIconOption('fastfood', 'No Junk', Icons.no_food_rounded),
    HabitIconOption('people', 'Social', Icons.groups_rounded),
    HabitIconOption('clean', 'Tidy', Icons.cleaning_services_rounded),
    HabitIconOption('pet', 'Pet Care', Icons.pets_rounded),
  ];

  /// 32 curated emojis for HabitKit-style expressive habit customization.
  static const List<String> emojis = [
    '🔥', '💪', '🏃', '💧', '📚', '🧘', '💻', '😴',
    '✍️', '🚶', '🚴', '🥗', '☕', '💊', '🎸', '🎨',
    '🌍', '💰', '☀️', '⏱️', '🧠', '⭐', '✅', '🎯',
    '🚫', '📵', '🚭', '🍺', '🍔', '🤝', '🧹', '🐾',
  ];

  /// Curated starter templates shown during first-run onboarding.
  static const List<StarterHabitTemplate> starterTemplates = [
    StarterHabitTemplate(
      id: 'tpl_workout',
      name: 'Move Your Body',
      description: 'Gym, run, or 30m workout',
      icon: 'fitness',
      colorHex: '#8B5CF6',
      category: 'Fitness',
      defaultReminder: '07:30',
    ),
    StarterHabitTemplate(
      id: 'tpl_water',
      name: 'Hydrate',
      description: 'Drink 8 glasses of water',
      icon: 'water',
      colorHex: '#38BDF8',
      trackingType: TrackingType.count,
      targetValue: 8,
      unit: 'glasses',
      category: 'Health',
      defaultReminder: '11:00',
    ),
    StarterHabitTemplate(
      id: 'tpl_read',
      name: 'Read Daily',
      description: '20 pages of a good book',
      icon: 'book',
      colorHex: '#22C58B',
      trackingType: TrackingType.measurement,
      targetValue: 20,
      unit: 'pages',
      category: 'Learning',
      defaultReminder: '21:30',
    ),
    StarterHabitTemplate(
      id: 'tpl_deep_work',
      name: 'Deep Work',
      description: '90 mins of focused work',
      icon: 'timer',
      colorHex: '#F5A623',
      category: 'Work',
      defaultReminder: '09:30',
    ),
    StarterHabitTemplate(
      id: 'tpl_meditate',
      name: 'Mindfulness',
      description: '10 mins breathing or journaling',
      icon: 'meditate',
      colorHex: '#14B8A6',
      category: 'Mind',
      defaultReminder: '08:00',
    ),
    StarterHabitTemplate(
      id: 'tpl_quit_scroll',
      name: 'No Late Scrolling',
      description: 'Phone away after 10:30 PM',
      icon: 'phone_off',
      colorHex: '#F45B84',
      habitMode: HabitMode.quit,
      category: 'Quit',
    ),
    StarterHabitTemplate(
      id: 'tpl_sleep',
      name: 'Sleep 8 Hours',
      description: 'Consistent lights-out schedule',
      icon: 'sleep',
      colorHex: '#A78BFA',
      category: 'Health',
      defaultReminder: '22:30',
    ),
    StarterHabitTemplate(
      id: 'tpl_walk',
      name: 'Daily Walk',
      description: 'Get outside for fresh air',
      icon: 'walk',
      colorHex: '#84CC16',
      trackingType: TrackingType.measurement,
      targetValue: 5,
      unit: 'km',
      category: 'Fitness',
    ),
  ];

  static Color parseColor(String hex) {
    final cleaned = hex.replaceAll('#', '').trim();
    if (cleaned.length == 6) {
      final parsed = int.tryParse('FF$cleaned', radix: 16);
      if (parsed != null) return Color(parsed);
    }
    return const Color(0xFFFF6B4A);
  }

  static IconData iconFor(String key) {
    for (final item in icons) {
      if (item.key == key) return item.icon;
    }
    return Icons.bolt_rounded;
  }
}
