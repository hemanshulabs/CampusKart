import 'package:flutter/material.dart';

abstract final class KartColors {
  static const canvas = Color(0xFFF7F7F7); // Light gray background
  static const surface = Color(0xFFFFFFFF); // Pure white cards/inputs
  static const ink = Color(0xFF191919); // Almost black text
  static const muted = Color(0xFF767676); // Gray text
  static const primary = Color(0xFFEB1700); // DoorDash Red
  static const primaryDark = Color(0xFFB31200); // Darker red
  static const line = Color(0xFFE8E8E8); // Borders
}

ThemeData buildCampusKartTheme() {
  final scheme =
      ColorScheme.fromSeed(
        seedColor: KartColors.primary,
        surface: KartColors.canvas,
      ).copyWith(
        primary: KartColors.primary,
        onPrimary: Colors.white,
        onSurface: KartColors.ink,
      );

  return ThemeData(
    useMaterial3: true,
    fontFamily: 'CampusSans',
    colorScheme: scheme,
    scaffoldBackgroundColor: KartColors.canvas,
    textTheme: const TextTheme().apply(
      fontFamily: 'CampusSans',
      bodyColor: KartColors.ink,
      displayColor: KartColors.ink,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: KartColors.canvas,
      foregroundColor: KartColors.ink,
      elevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        fontFamily: 'CampusSans',
        color: KartColors.ink,
        fontSize: 19,
        fontWeight: FontWeight.w700,
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        textStyle: const TextStyle(
          fontFamily: 'CampusSans',
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        textStyle: const TextStyle(
          fontFamily: 'CampusSans',
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: KartColors.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      hintStyle: const TextStyle(
        color: KartColors.muted,
        fontSize: 14,
        fontFamily: 'CampusSans',
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: KartColors.line),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: KartColors.line),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: KartColors.primary, width: 1.5),
      ),
    ),
  );
}
