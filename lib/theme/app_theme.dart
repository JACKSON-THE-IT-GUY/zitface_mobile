import 'package:flutter/material.dart';

class AppColors {
  static const Color accent = Color(0xFFC62828);
  static const Color pageBackground = Color(0xFFF3F5F7);
  static const Color darkPageBackground = Color(0xFF14181C);
  static const Color surface = Colors.white;
  static const Color darkSurface = Color(0xFF1E2429);
  static const Color secondarySurface = Color(0xFFEBEFF2);
  static const Color darkSecondarySurface = Color(0xFF282F35);
  static const Color textPrimary = Color(0xFF182027);
  static const Color darkTextPrimary = Color(0xFFF0F3F5);
  static const Color textSecondary = Color(0xFF59656E);
  static const Color darkTextSecondary = Color(0xFFB3BEC6);
  static const Color border = Color(0xFFDCE2E6);
  static const Color darkBorder = Color(0xFF3B454D);
  static const Color onAccent = Colors.white;
}

class AppTheme {
  static const Color primaryColor = AppColors.accent;

  static final ThemeData darkTheme = ThemeData(
    brightness: Brightness.dark,
    useMaterial3: true,
    scaffoldBackgroundColor: AppColors.darkPageBackground,
    colorScheme:
        ColorScheme.fromSeed(
          seedColor: AppColors.accent,
          brightness: Brightness.dark,
        ).copyWith(
          surface: AppColors.darkSurface,
          surfaceContainer: AppColors.darkSurface,
          surfaceContainerLow: AppColors.darkSurface,
          surfaceContainerHigh: AppColors.darkSecondarySurface,
          surfaceContainerHighest: AppColors.darkSecondarySurface,
          onSurface: AppColors.darkTextPrimary,
          onSurfaceVariant: AppColors.darkTextSecondary,
          outline: AppColors.darkBorder,
          surfaceTint: Colors.transparent,
        ),
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.darkSurface,
      foregroundColor: AppColors.darkTextPrimary,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
    ),
    inputDecorationTheme: const InputDecorationTheme(
      hintStyle: TextStyle(color: AppColors.darkTextSecondary),
    ),
  );

  static final ThemeData lightTheme = ThemeData(
    brightness: Brightness.light,
    useMaterial3: true,
    scaffoldBackgroundColor: AppColors.pageBackground,
    colorScheme:
        ColorScheme.fromSeed(
          seedColor: AppColors.accent,
          brightness: Brightness.light,
        ).copyWith(
          surface: AppColors.surface,
          surfaceContainer: AppColors.surface,
          surfaceContainerLow: AppColors.surface,
          surfaceContainerHigh: AppColors.secondarySurface,
          surfaceContainerHighest: AppColors.secondarySurface,
          onSurface: AppColors.textPrimary,
          onSurfaceVariant: AppColors.textSecondary,
          outline: AppColors.border,
        ),
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.surface,
      foregroundColor: AppColors.textPrimary,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
    ),
    inputDecorationTheme: const InputDecorationTheme(
      hintStyle: TextStyle(color: AppColors.textSecondary),
    ),
  );
}

final ValueNotifier<ThemeMode> themeNotifier = ValueNotifier(ThemeMode.light);
