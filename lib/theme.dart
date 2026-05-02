import 'package:flutter/material.dart';

// Theme controller (singleton) to toggle between light and dark mode.
class ThemeController extends ChangeNotifier {
  ThemeMode _mode = ThemeMode.dark;

  ThemeMode get mode => _mode;
  bool get isDark => _mode == ThemeMode.dark;

  void toggle() {
    _mode = isDark ? ThemeMode.light : ThemeMode.dark;
    notifyListeners();
  }

  void setMode(ThemeMode m) {
    _mode = m;
    notifyListeners();
  }

  static final ThemeController instance = ThemeController._();
  ThemeController._();
}

// Theme extension carrying the palette used across the app.
class AppPalette extends ThemeExtension<AppPalette> {
  final Color background;
  final Color surface;
  final Color accent;
  final Color text;
  final Color divider;
  final Color muted;
  final Color low;
  final Color border;
  final Color inputFill;
  final Color future;
  final Color dim;
  final Color inactive;
  final Color deleteBg;
  final Color danger;

  const AppPalette({
    required this.background,
    required this.surface,
    required this.accent,
    required this.text,
    required this.divider,
    required this.muted,
    required this.low,
    required this.border,
    required this.inputFill,
    required this.future,
    required this.dim,
    required this.inactive,
    required this.deleteBg,
    required this.danger,
  });

  static AppPalette of(BuildContext context) => Theme.of(context).extension<AppPalette>()!;

  @override
  AppPalette copyWith({
    Color? background,
    Color? surface,
    Color? accent,
    Color? text,
    Color? divider,
    Color? muted,
    Color? low,
    Color? border,
    Color? inputFill,
    Color? future,
    Color? dim,
    Color? inactive,
    Color? deleteBg,
    Color? danger,
  }) {
    return AppPalette(
      background: background ?? this.background,
      surface: surface ?? this.surface,
      accent: accent ?? this.accent,
      text: text ?? this.text,
      divider: divider ?? this.divider,
      muted: muted ?? this.muted,
      low: low ?? this.low,
      border: border ?? this.border,
      inputFill: inputFill ?? this.inputFill,
      future: future ?? this.future,
      dim: dim ?? this.dim,
      inactive: inactive ?? this.inactive,
      deleteBg: deleteBg ?? this.deleteBg,
      danger: danger ?? this.danger,
    );
  }

  @override
  AppPalette lerp(ThemeExtension<AppPalette>? other, double t) {
    if (other is! AppPalette) return this;
    return AppPalette(
      background: Color.lerp(background, other.background, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      text: Color.lerp(text, other.text, t)!,
      divider: Color.lerp(divider, other.divider, t)!,
      muted: Color.lerp(muted, other.muted, t)!,
      low: Color.lerp(low, other.low, t)!,
      border: Color.lerp(border, other.border, t)!,
      inputFill: Color.lerp(inputFill, other.inputFill, t)!,
      future: Color.lerp(future, other.future, t)!,
      dim: Color.lerp(dim, other.dim, t)!,
      inactive: Color.lerp(inactive, other.inactive, t)!,
      deleteBg: Color.lerp(deleteBg, other.deleteBg, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
    );
  }
}

// Dark palette (previous app colors)
const AppPalette darkPalette = AppPalette(
  background: Color(0xFF080810),
  surface: Color(0xFF13131F),
  accent: Color(0xFF7F77DD),
  text: Color(0xFFF5F5F7),
  divider: Color(0xFF1E1E2E),
  muted: Color(0xFF666680),
  low: Color(0xFF444460),
  border: Color(0xFF2A2A3E),
  inputFill: Color(0xFF0E0E1A),
  future: Color(0xFF0D0D18),
  dim: Color(0xFF333345),
  inactive: Color(0xFF888890),
  deleteBg: Color(0xFF2A1A1A),
  danger: Color(0xFFE24B4A),
);

// Light palette
const AppPalette lightPalette = AppPalette(
  background: Color(0xFFF6F6F9),
  surface: Color(0xFFFFFFFF),
  accent: Color(0xFF3B82F6),
  text: Color(0xFF0B1020),
  divider: Color(0xFFE6E6EA),
  muted: Color(0xFF9B9BA6),
  low: Color(0xFF6F6F7A),
  border: Color(0xFFE0E0E8),
  inputFill: Color(0xFFF2F2F6),
  future: Color(0xFFF7F7FA),
  dim: Color(0xFFDADADF),
  inactive: Color(0xFFB7B7C0),
  deleteBg: Color(0xFFFDECEC),
  danger: Color(0xFFE24B4A),
);

class AppTheme {
  static final ThemeData darkTheme = ThemeData.dark().copyWith(
    scaffoldBackgroundColor: darkPalette.background,
    colorScheme: const ColorScheme.dark().copyWith(
      primary: darkPalette.accent,
      surface: darkPalette.surface,
      background: darkPalette.background,
    ),
    textTheme: const TextTheme(
      headlineLarge: TextStyle(fontSize: 36, fontWeight: FontWeight.bold),
      titleLarge: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
    ),
    extensions: <ThemeExtension<dynamic>>[darkPalette],
  );

  static final ThemeData lightTheme = ThemeData.light().copyWith(
    scaffoldBackgroundColor: lightPalette.background,
    colorScheme: const ColorScheme.light().copyWith(
      primary: lightPalette.accent,
      surface: lightPalette.surface,
      background: lightPalette.background,
    ),
    textTheme: const TextTheme(
      headlineLarge: TextStyle(fontSize: 36, fontWeight: FontWeight.bold),
      titleLarge: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
    ),
    extensions: <ThemeExtension<dynamic>>[lightPalette],
  );
}
