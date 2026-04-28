import 'package:flutter/material.dart';

class AppColors {
  static const Color background = Color(0xFF080810);
  static const Color surface = Color(0xFF13131F);
  static const Color accent = Color(0xFF7F77DD); // purple accent (updated)
  static const Color text = Color(0xFFF5F5F7);
  static const Color divider = Color(0xFF1E1E2E);
  static const Color muted = Color(0xFF666680);
  static const Color low = Color(0xFF444460);
  static const Color border = Color(0xFF2A2A3E);
  static const Color inputFill = Color(0xFF0E0E1A);
  static const Color future = Color(0xFF0D0D18);
  static const Color dim = Color(0xFF333345);
  static const Color inactive = Color(0xFF888890);
  static const Color deleteBg = Color(0xFF2A1A1A);
  static const Color danger = Color(0xFFE24B4A);
}

class AppTheme {
  static ThemeData get theme => ThemeData.dark().copyWith(
        scaffoldBackgroundColor: AppColors.background,
        colorScheme: const ColorScheme.dark(
          primary: AppColors.accent,
          surface: AppColors.surface,
        ),
        textTheme: const TextTheme(
          headlineLarge: TextStyle(fontSize: 36, fontWeight: FontWeight.bold),
          titleLarge: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
        ),
      );
}
