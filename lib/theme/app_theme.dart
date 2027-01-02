import 'package:flutter/material.dart';

class AppColors {
  static const background = Color(0xFF080B14);
  static const surface = Color(0xFF111827);
  static const surfaceElevated = Color(0xFF182235);
  static const primary = Color(0xFF8B5CF6);
  static const primaryLight = Color(0xFFC4B5FD);
  static const accent = Color(0xFF22D3EE);
  static const text = Color(0xFFF8FAFC);
  static const muted = Color(0xFF94A3B8);
}

ThemeData buildAppTheme() {
  final colorScheme = ColorScheme.fromSeed(
    seedColor: AppColors.primary,
    brightness: Brightness.dark,
  ).copyWith(
    primary: AppColors.primary,
    secondary: AppColors.accent,
    surface: AppColors.surface,
  );

  return ThemeData.dark(useMaterial3: true).copyWith(
    colorScheme: colorScheme,
    scaffoldBackgroundColor: AppColors.background,
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.background,
      foregroundColor: AppColors.text,
      elevation: 0,
      centerTitle: false,
    ),
    cardTheme: CardTheme(
      color: AppColors.surface,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: Color(0x1FFFFFFF)),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.surface,
      hintStyle: const TextStyle(color: AppColors.muted),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide.none,
      ),
    ),
    navigationRailTheme: const NavigationRailThemeData(
      backgroundColor: AppColors.surface,
      selectedIconTheme: IconThemeData(color: AppColors.primaryLight),
      unselectedIconTheme: IconThemeData(color: AppColors.muted),
    ),
  );
}
