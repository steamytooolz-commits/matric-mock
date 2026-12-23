import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

/// Central palette and theme for Matric Mock.
class AppColors {
  static const background = Color(0xFF0B0F14);
  static const surface = Color(0xFF141A22);
  static const surfaceHigh = Color(0xFF1C2430);
  static const stroke = Color(0xFF26303D);
  static const textPrimary = Color(0xFFE9EEF6);
  static const textSecondary = Color(0xFF9AA7B8);
  static const success = Color(0xFF3DDC97);
  static const warning = Color(0xFFFFB020);
  static const danger = Color(0xFFFF5D5D);
  static const info = Color(0xFF5BA8FF);

  static const english = Color(0xFF6C8CFF);
  static const mathsLit = Color(0xFF2FD1A6);
  static const tourism = Color(0xFFFF9F43);
  static const consumer = Color(0xFFB983FF);
}

ThemeData buildAppTheme() {
  const scheme = ColorScheme.dark(
    primary: Color(0xFF5BA8FF),
    onPrimary: Color(0xFF06121F),
    secondary: Color(0xFF3DDC97),
    onSecondary: Color(0xFF04140D),
    surface: AppColors.surface,
    onSurface: AppColors.textPrimary,
    error: AppColors.danger,
    onError: Colors.white,
  );

  final base = ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorScheme: scheme,
    scaffoldBackgroundColor: AppColors.background,
    canvasColor: AppColors.background,
    splashFactory: InkSparkle.splashFactory,
  );

  return base.copyWith(
    textTheme: base.textTheme
        .apply(bodyColor: AppColors.textPrimary, displayColor: AppColors.textPrimary)
        .copyWith(
          headlineSmall: const TextStyle(fontWeight: FontWeight.w700, letterSpacing: -0.4),
          titleLarge: const TextStyle(fontWeight: FontWeight.w700, letterSpacing: -0.2),
          titleMedium: const TextStyle(fontWeight: FontWeight.w600),
          bodyMedium: const TextStyle(height: 1.45),
        ),
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.background,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      centerTitle: false,
      systemOverlayStyle: SystemUiOverlayStyle.light,
      titleTextStyle: TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.w700,
        color: AppColors.textPrimary,
      ),
    ),
    cardTheme: CardThemeData(
      color: AppColors.surface,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: AppColors.stroke),
      ),
      margin: EdgeInsets.zero,
    ),
    dividerTheme: const DividerThemeData(color: AppColors.stroke, thickness: 1, space: 1),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.surfaceHigh,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.stroke),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.stroke),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFF5BA8FF), width: 1.5),
      ),
      hintStyle: const TextStyle(color: AppColors.textSecondary),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 50),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 48),
        side: const BorderSide(color: AppColors.stroke),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: const Color(0xFF5BA8FF)),
    ),
    chipTheme: base.chipTheme.copyWith(
      backgroundColor: AppColors.surfaceHigh,
      side: const BorderSide(color: AppColors.stroke),
      labelStyle: const TextStyle(color: AppColors.textSecondary, fontSize: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: AppColors.surface,
      indicatorColor: const Color(0xFF5BA8FF).withValues(alpha: 0.18),
      labelTextStyle: WidgetStateProperty.all(
        const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.textSecondary),
      ),
      height: 66,
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: AppColors.surfaceHigh,
      contentTextStyle: const TextStyle(color: AppColors.textPrimary),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    sliderTheme: base.sliderTheme.copyWith(
      activeTrackColor: const Color(0xFF5BA8FF),
      inactiveTrackColor: AppColors.stroke,
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(color: Color(0xFF5BA8FF)),
  );
}

/// Accent colour for a subject id.
Color accentFor(String subjectId) {
  switch (subjectId) {
    case 'english':
      return AppColors.english;
    case 'maths_lit':
      return AppColors.mathsLit;
    case 'tourism':
      return AppColors.tourism;
    case 'consumer':
      return AppColors.consumer;
    default:
      return AppColors.info;
  }
}
