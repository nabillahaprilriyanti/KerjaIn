import 'package:flutter/material.dart';

/// Tactical Navy & Slate theme: Deep Navy (#0F172A), Steel Blue (#2563EB),
/// Cool Slate (#F1F5F9), Crisp White (#FFFFFF), and Slate Border (#CBD5E1).
class AppColors {
  AppColors._();

  static const Color primaryBlue = Color(0xFF0F1E3A);
  static const Color accentBlue = Color(0xFF1A2F56);
  static const Color softBlue = Color(0xFFF1F5F9);
  static const Color pageBg = Color(0xFFF4F6F9);
  static const Color white = Color(0xFFFFFFFF);
  static const Color black = Color(0xFF0F172A);
  static const Color textMuted = Color(0xFF64748B);
  static const Color borderGray = Color(0xFFE2E8F0);
  static const Color okBg = Color(0xFFECFDF5);
  static const Color okText = Color(0xFF047857);
  static const Color nokBg = Color(0xFFFEF2F2);
  static const Color nokText = Color(0xFFB91C1C);
}

class AppConstants {
  AppConstants._();

  static const String appTitle = 'KerjaIn';
  static const String appSubtitle = 'Daily Check List • Gantry Crane Open Storage';
  static const String fullAppTitle = 'KerjaIn - Daily Check List';

  static const List<String> shifts = ['Shift 1', 'Shift 2'];
  static const List<String> jalurs = ['1', '2', '3', '4', '5', '6', '7'];

  static const List<String> routineActivities = [
    'Check Handle / Tuas',
    'Check Long Travel',
    'Check Cross Travel',
    'Check Hoist Kabin',
    'Check Hoist Lawan Kabin',
    'Check Kabin',
    'Check Alarm',
    'Check Warning Light',
    'Check Sirine',
    'Check Light System',
    'Check Hook',
    'Check Hook Lock',
    'Check Webbing Sling',
    'Check Rel',
    'Check Penumpukan Pipa',
  ];

  /// Default reminder times before end of shift.
  static TimeOfDay defaultReminderTimeForShift(String shift) {
    switch (shift) {
      case 'Shift 1':
        return const TimeOfDay(hour: 15, minute: 30);
      case 'Shift 2':
        return const TimeOfDay(hour: 23, minute: 30);
      default:
        return const TimeOfDay(hour: 15, minute: 30);
    }
  }
}

ThemeData buildAppTheme() {
  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.light,
    fontFamily: 'Roboto',
    scaffoldBackgroundColor: AppColors.pageBg,
    canvasColor: AppColors.white,
    cardColor: AppColors.white,
    dividerColor: AppColors.borderGray,
    colorScheme: const ColorScheme(
      brightness: Brightness.light,
      primary: AppColors.primaryBlue,
      onPrimary: AppColors.white,
      secondary: AppColors.softBlue,
      onSecondary: AppColors.black,
      error: AppColors.black,
      onError: AppColors.white,
      surface: AppColors.white,
      onSurface: AppColors.black,
      outline: AppColors.borderGray,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.primaryBlue,
      foregroundColor: AppColors.white,
      elevation: 0,
      scrolledUnderElevation: 0,
      iconTheme: IconThemeData(color: AppColors.white),
      titleTextStyle: TextStyle(
        color: AppColors.white,
        fontSize: 18,
        fontWeight: FontWeight.w700,
      ),
    ),
    textTheme: const TextTheme(
      bodyLarge: TextStyle(color: AppColors.black),
      bodyMedium: TextStyle(color: AppColors.black),
      bodySmall: TextStyle(color: AppColors.black),
      titleLarge: TextStyle(color: AppColors.black, fontWeight: FontWeight.w700),
      titleMedium: TextStyle(color: AppColors.black, fontWeight: FontWeight.w600),
      titleSmall: TextStyle(color: AppColors.black, fontWeight: FontWeight.w600),
      labelLarge: TextStyle(color: AppColors.black, fontWeight: FontWeight.w600),
    ),
    iconTheme: const IconThemeData(color: AppColors.black),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.white,
      labelStyle: const TextStyle(color: AppColors.black),
      hintStyle: TextStyle(color: AppColors.black.withValues(alpha: 0.55)),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(2),
        borderSide: const BorderSide(color: AppColors.borderGray, width: 1),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(2),
        borderSide: const BorderSide(color: AppColors.borderGray, width: 1),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(2),
        borderSide: const BorderSide(color: AppColors.primaryBlue, width: 1.5),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.primaryBlue,
        foregroundColor: AppColors.white,
        disabledBackgroundColor: AppColors.borderGray,
        disabledForegroundColor: AppColors.black.withValues(alpha: 0.45),
        elevation: 0,
        minimumSize: const Size(double.infinity, 48),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(2),
        ),
        textStyle: const TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w700,
          color: AppColors.white,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        backgroundColor: AppColors.white,
        foregroundColor: AppColors.black,
        side: const BorderSide(color: AppColors.borderGray, width: 1),
        minimumSize: const Size(0, 44),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(2),
        ),
        textStyle: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: AppColors.black,
        ),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: AppColors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(2),
        side: const BorderSide(color: AppColors.borderGray),
      ),
      titleTextStyle: const TextStyle(
        color: AppColors.black,
        fontSize: 18,
        fontWeight: FontWeight.w700,
      ),
      contentTextStyle: const TextStyle(
        color: AppColors.black,
        fontSize: 15,
      ),
    ),
    snackBarTheme: const SnackBarThemeData(
      backgroundColor: AppColors.softBlue,
      contentTextStyle: TextStyle(
        color: AppColors.black,
        fontSize: 14,
        fontWeight: FontWeight.w600,
      ),
      behavior: SnackBarBehavior.floating,
    ),
  );
}
