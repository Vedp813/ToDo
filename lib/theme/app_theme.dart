import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Five curated modern HabitKit-inspired palettes:
/// Deep neutral slate/black canvases so vibrant per-habit neon/pastel tile grids pop.
enum TodoThemePreset {
  midnightEmber('midnight_ember', 'HabitKit Dark'),
  sacredParchment('sacred_parchment', 'Clean Light'),
  indigoDusk('indigo_dusk', 'Midnight Violet'),
  emeraldDawn('emerald_dawn', 'Nordic Slate'),
  pureOled('pure_oled', 'Pure OLED');

  final String id;
  final String label;
  const TodoThemePreset(this.id, this.label);

  bool get isLight => this == TodoThemePreset.sacredParchment;

  static TodoThemePreset fromId(String? raw) {
    for (final p in TodoThemePreset.values) {
      if (p.id == raw) return p;
    }
    return TodoThemePreset.midnightEmber;
  }
}

/// Semantic palette powering To-Done's crisp HabitKit-inspired visual system.
class HabitPalette extends ThemeExtension<HabitPalette> {
  final TodoThemePreset preset;
  final Brightness brightness;
  final Color bgTop;
  final Color bgMiddle;
  final Color bgBottom;
  final Color auraColor;
  final Color bg;
  final Color surface;
  final Color card;
  final Color cardElevated;
  final Color border;
  final Color tileEmpty;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color accent;
  final Color accentSoft;
  final Color onAccent;
  final Color success;
  final Color danger;
  final Color warning;

  const HabitPalette({
    this.preset = TodoThemePreset.midnightEmber,
    this.brightness = Brightness.dark,
    required this.bgTop,
    required this.bgMiddle,
    required this.bgBottom,
    required this.auraColor,
    required this.bg,
    required this.surface,
    required this.card,
    required this.cardElevated,
    required this.border,
    required this.tileEmpty,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.accent,
    required this.accentSoft,
    required this.onAccent,
    required this.success,
    required this.danger,
    required this.warning,
  });

  bool get isDark => brightness == Brightness.dark;

  static HabitPalette of(BuildContext context) =>
      Theme.of(context).extension<HabitPalette>()!;

  static HabitPalette forPreset(TodoThemePreset preset) {
    switch (preset) {
      case TodoThemePreset.midnightEmber:
        return darkHabitPalette;
      case TodoThemePreset.sacredParchment:
        return lightHabitPalette;
      case TodoThemePreset.indigoDusk:
        return indigoDuskPalette;
      case TodoThemePreset.emeraldDawn:
        return emeraldDawnPalette;
      case TodoThemePreset.pureOled:
        return oledDarkHabitPalette;
    }
  }

  @override
  HabitPalette copyWith({
    TodoThemePreset? preset,
    Brightness? brightness,
    Color? bgTop,
    Color? bgMiddle,
    Color? bgBottom,
    Color? auraColor,
    Color? bg,
    Color? surface,
    Color? card,
    Color? cardElevated,
    Color? border,
    Color? tileEmpty,
    Color? textPrimary,
    Color? textSecondary,
    Color? textMuted,
    Color? accent,
    Color? accentSoft,
    Color? onAccent,
    Color? success,
    Color? danger,
    Color? warning,
  }) {
    return HabitPalette(
      preset: preset ?? this.preset,
      brightness: brightness ?? this.brightness,
      bgTop: bgTop ?? this.bgTop,
      bgMiddle: bgMiddle ?? this.bgMiddle,
      bgBottom: bgBottom ?? this.bgBottom,
      auraColor: auraColor ?? this.auraColor,
      bg: bg ?? this.bg,
      surface: surface ?? this.surface,
      card: card ?? this.card,
      cardElevated: cardElevated ?? this.cardElevated,
      border: border ?? this.border,
      tileEmpty: tileEmpty ?? this.tileEmpty,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textMuted: textMuted ?? this.textMuted,
      accent: accent ?? this.accent,
      accentSoft: accentSoft ?? this.accentSoft,
      onAccent: onAccent ?? this.onAccent,
      success: success ?? this.success,
      danger: danger ?? this.danger,
      warning: warning ?? this.warning,
    );
  }

  @override
  HabitPalette lerp(ThemeExtension<HabitPalette>? other, double t) {
    if (other is! HabitPalette) return this;
    return HabitPalette(
      preset: t < 0.5 ? preset : other.preset,
      brightness: t < 0.5 ? brightness : other.brightness,
      bgTop: Color.lerp(bgTop, other.bgTop, t)!,
      bgMiddle: Color.lerp(bgMiddle, other.bgMiddle, t)!,
      bgBottom: Color.lerp(bgBottom, other.bgBottom, t)!,
      auraColor: Color.lerp(auraColor, other.auraColor, t)!,
      bg: Color.lerp(bg, other.bg, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      card: Color.lerp(card, other.card, t)!,
      cardElevated: Color.lerp(cardElevated, other.cardElevated, t)!,
      border: Color.lerp(border, other.border, t)!,
      tileEmpty: Color.lerp(tileEmpty, other.tileEmpty, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      accentSoft: Color.lerp(accentSoft, other.accentSoft, t)!,
      onAccent: Color.lerp(onAccent, other.onAccent, t)!,
      success: Color.lerp(success, other.success, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
    );
  }
}

/// 1. HabitKit Dark — Signature deep charcoal-obsidian canvas with Electric Violet brand accent.
const HabitPalette darkHabitPalette = HabitPalette(
  preset: TodoThemePreset.midnightEmber,
  brightness: Brightness.dark,
  bgTop: Color(0xFF0C0E14),
  bgMiddle: Color(0xFF0E1017),
  bgBottom: Color(0xFF0A0B10),
  auraColor: Color(0xFF8B5CF6),
  bg: Color(0xFF0B0D13),
  surface: Color(0xFF141720),
  card: Color(0xFF151822),
  cardElevated: Color(0xFF1D212E),
  border: Color(0xFF242938),
  tileEmpty: Color(0xFF1E2230),
  textPrimary: Color(0xFFF8FAFC),
  textSecondary: Color(0xFF94A3B8),
  textMuted: Color(0xFF64748B),
  accent: Color(0xFF8B5CF6),
  accentSoft: Color(0x248B5CF6),
  onAccent: Color(0xFFFFFFFF),
  success: Color(0xFF10B981),
  danger: Color(0xFFEF4444),
  warning: Color(0xFFF59E0B),
);

/// 2. Clean Light — Crisp iOS neutral snow canvas where pastel/vibrant habit tiles pop.
const HabitPalette lightHabitPalette = HabitPalette(
  preset: TodoThemePreset.sacredParchment,
  brightness: Brightness.light,
  bgTop: Color(0xFFF8FAFC),
  bgMiddle: Color(0xFFF3F5F9),
  bgBottom: Color(0xFFEEF2F7),
  auraColor: Color(0xFF7C3AED),
  bg: Color(0xFFF3F5F9),
  surface: Color(0xFFFFFFFF),
  card: Color(0xFFFFFFFF),
  cardElevated: Color(0xFFF1F5F9),
  border: Color(0xFFE2E8F0),
  tileEmpty: Color(0xFFE9EEF5),
  textPrimary: Color(0xFF0F172A),
  textSecondary: Color(0xFF475569),
  textMuted: Color(0xFF94A3B8),
  accent: Color(0xFF7C3AED),
  accentSoft: Color(0x187C3AED),
  onAccent: Color(0xFFFFFFFF),
  success: Color(0xFF059669),
  danger: Color(0xFFDC2626),
  warning: Color(0xFFD97706),
);

/// 3. Midnight Violet — Rich deep cosmos dark theme with soft lavender-indigo glow.
const HabitPalette indigoDuskPalette = HabitPalette(
  preset: TodoThemePreset.indigoDusk,
  brightness: Brightness.dark,
  bgTop: Color(0xFF0D0B1A),
  bgMiddle: Color(0xFF131026),
  bgBottom: Color(0xFF090813),
  auraColor: Color(0xFFA78BFA),
  bg: Color(0xFF0B0917),
  surface: Color(0xFF16132B),
  card: Color(0xFF181530),
  cardElevated: Color(0xFF211D3F),
  border: Color(0xFF2C2752),
  tileEmpty: Color(0xFF231F42),
  textPrimary: Color(0xFFF5F3FF),
  textSecondary: Color(0xFFC4B5FD),
  textMuted: Color(0xFF7C72A0),
  accent: Color(0xFFA78BFA),
  accentSoft: Color(0x24A78BFA),
  onAccent: Color(0xFF120E24),
  success: Color(0xFF34D399),
  danger: Color(0xFFF87171),
  warning: Color(0xFFFBBF24),
);

/// 4. Nordic Slate — Cool developer GitHub-dark inspired graphite & emerald accent.
const HabitPalette emeraldDawnPalette = HabitPalette(
  preset: TodoThemePreset.emeraldDawn,
  brightness: Brightness.dark,
  bgTop: Color(0xFF0D1117),
  bgMiddle: Color(0xFF10151D),
  bgBottom: Color(0xFF0A0D12),
  auraColor: Color(0xFF22C58B),
  bg: Color(0xFF0D1117),
  surface: Color(0xFF161B22),
  card: Color(0xFF161B22),
  cardElevated: Color(0xFF21262D),
  border: Color(0xFF30363D),
  tileEmpty: Color(0xFF21262D),
  textPrimary: Color(0xFFF0F6FC),
  textSecondary: Color(0xFF8B949E),
  textMuted: Color(0xFF6E7681),
  accent: Color(0xFF22C58B),
  accentSoft: Color(0x2222C58B),
  onAccent: Color(0xFF061912),
  success: Color(0xFF22C58B),
  danger: Color(0xFFF85149),
  warning: Color(0xFFD29922),
);

/// 5. Pure OLED — True #000000 AMOLED black canvas (HabitKit OLED signature).
const HabitPalette oledDarkHabitPalette = HabitPalette(
  preset: TodoThemePreset.pureOled,
  brightness: Brightness.dark,
  bgTop: Color(0xFF000000),
  bgMiddle: Color(0xFF000000),
  bgBottom: Color(0xFF000000),
  auraColor: Color(0xFF8B5CF6),
  bg: Color(0xFF000000),
  surface: Color(0xFF0D0E12),
  card: Color(0xFF101218),
  cardElevated: Color(0xFF181B24),
  border: Color(0xFF222633),
  tileEmpty: Color(0xFF181B24),
  textPrimary: Color(0xFFFFFFFF),
  textSecondary: Color(0xFF94A3B8),
  textMuted: Color(0xFF64748B),
  accent: Color(0xFF8B5CF6),
  accentSoft: Color(0x248B5CF6),
  onAccent: Color(0xFFFFFFFF),
  success: Color(0xFF10B981),
  danger: Color(0xFFEF4444),
  warning: Color(0xFFF59E0B),
);

class AppTheme {
  static ThemeData forPreset(TodoThemePreset preset) =>
      buildFromPalette(HabitPalette.forPreset(preset));

  static ThemeData buildTheme(Brightness brightness, {bool oledBlack = false}) {
    if (brightness == Brightness.light) {
      return buildFromPalette(lightHabitPalette);
    }
    return buildFromPalette(oledBlack ? oledDarkHabitPalette : darkHabitPalette);
  }

  static ThemeData buildFromPalette(HabitPalette p) {
    final isDark = p.isDark;
    final base = isDark
        ? ThemeData.dark(useMaterial3: true)
        : ThemeData.light(useMaterial3: true);

    return base.copyWith(
      brightness: p.brightness,
      scaffoldBackgroundColor: p.bgBottom,
      splashColor: p.accent.withValues(alpha: 0.12),
      highlightColor: Colors.transparent,
      colorScheme: ColorScheme(
        brightness: p.brightness,
        primary: p.accent,
        onPrimary: p.onAccent,
        secondary: p.success,
        onSecondary: Colors.white,
        error: p.danger,
        onError: Colors.white,
        surface: p.surface,
        onSurface: p.textPrimary,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        foregroundColor: p.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        systemOverlayStyle: (isDark
                ? SystemUiOverlayStyle.light
                : SystemUiOverlayStyle.dark)
            .copyWith(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
          statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
        ),
      ),
      cardTheme: CardThemeData(
        color: p.card,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: p.border, width: 1),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: p.cardElevated,
        hintStyle: TextStyle(color: p.textMuted, fontSize: 14),
        labelStyle: TextStyle(color: p.textSecondary),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: p.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: p.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: p.accent, width: 1.5),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: p.surface,
        modalBackgroundColor: p.surface,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        insetPadding: const EdgeInsets.fromLTRB(20, 12, 20, 92),
        backgroundColor: isDark ? p.cardElevated : const Color(0xFF0F172A),
        contentTextStyle: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w600,
          fontSize: 13.5,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: p.border),
        ),
      ),
      dividerTheme: DividerThemeData(color: p.border, thickness: 1),
      extensions: <ThemeExtension<dynamic>>[p],
    );
  }

  static final ThemeData darkTheme = buildFromPalette(darkHabitPalette);
  static final ThemeData oledDarkTheme = buildFromPalette(oledDarkHabitPalette);
  static final ThemeData lightTheme = buildFromPalette(lightHabitPalette);
}
