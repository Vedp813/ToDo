import 'package:flutter/material.dart';

// Theme controller (singleton) to toggle between light and dark mode.
class ThemeController extends ChangeNotifier {
  ThemeMode _mode = ThemeMode.system;

  ThemeMode get mode => _mode;

  // Returns whether the effective theme is dark taking system preference
  // into account when `mode == ThemeMode.system`.
  bool isDarkEffective() {
    if (_mode == ThemeMode.dark) return true;
    if (_mode == ThemeMode.light) return false;
    final brightness = WidgetsBinding.instance.window.platformBrightness;
    return brightness == Brightness.dark;
  }

  void toggle() {
    // toggle between light and dark explicitly
    _mode = (_mode == ThemeMode.dark) ? ThemeMode.light : ThemeMode.dark;
    notifyListeners();
  }

  void setMode(ThemeMode m) {
    _mode = m;
    notifyListeners();
  }

  static final ThemeController instance = ThemeController._();
  ThemeController._();
}

class AppTextSize {
  static const double s10 = 10;
  static const double s11 = 11;
  static const double s12 = 12;
  static const double s13 = 13;
  static const double s14 = 14;
  static const double s15 = 15;
  static const double s16 = 16;
  static const double s18 = 18;
  static const double s20 = 20;
  static const double s22 = 22;
  static const double s30 = 30;
  static const double s36 = 36;
  static const double s42 = 42;
}

// Theme extension carrying the palette used across the app.
class AppPalette extends ThemeExtension<AppPalette> {
  final Color background;
  final Color surface;
  final Color card;
  final Color cardBorder;
  final Color accent;
  final Color success;
  final Color successSoft;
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
    required this.card,
    required this.cardBorder,
    required this.accent,
    required this.success,
    required this.successSoft,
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

  static AppPalette of(BuildContext context) =>
      Theme.of(context).extension<AppPalette>()!;

  @override
  AppPalette copyWith({
    Color? background,
    Color? surface,
    Color? card,
    Color? cardBorder,
    Color? accent,
    Color? success,
    Color? successSoft,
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
      card: card ?? this.card,
      cardBorder: cardBorder ?? this.cardBorder,
      accent: accent ?? this.accent,
      success: success ?? this.success,
      successSoft: successSoft ?? this.successSoft,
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
      card: Color.lerp(card, other.card, t)!,
      cardBorder: Color.lerp(cardBorder, other.cardBorder, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      success: Color.lerp(success, other.success, t)!,
      successSoft: Color.lerp(successSoft, other.successSoft, t)!,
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
  card: Color(0xFF13131F),
  cardBorder: Color(0xFF25253A),
  accent: Color(0xFF7F77DD),
  success: Color(0xFF34C759),
  successSoft: Color(0xFF15271B),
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
  card: Color(0xFFFFFFFF),
  cardBorder: Color(0xFFE8E8EF),
  accent: Color(0xFF3B82F6),
  success: Color(0xFF34C759),
  successSoft: Color(0xFFF1FBF3),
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
      headlineLarge: TextStyle(
        fontSize: AppTextSize.s36,
        fontWeight: FontWeight.bold,
      ),
      titleLarge: TextStyle(
        fontSize: AppTextSize.s22,
        fontWeight: FontWeight.bold,
      ),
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
      headlineLarge: TextStyle(
        fontSize: AppTextSize.s36,
        fontWeight: FontWeight.bold,
      ),
      titleLarge: TextStyle(
        fontSize: AppTextSize.s22,
        fontWeight: FontWeight.bold,
      ),
    ),
    extensions: <ThemeExtension<dynamic>>[lightPalette],
  );
}
