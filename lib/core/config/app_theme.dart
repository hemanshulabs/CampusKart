import 'package:flutter/material.dart';

abstract final class KartColors {
  static const canvas = Color(0xFFF6F6F5); // Warm light neutral background
  static const surface = Color(0xFFFFFFFF); // Pure white cards/sheets
  static const subtle = Color(0xFFEFEFED); // Soft fills, icon wells, chips
  static const ink = Color(0xFF161616); // Primary charcoal text
  static const inkSoft = Color(0xFF3A3A37); // Secondary dark text
  static const muted = Color(0xFF6B6B68); // Supporting metadata text
  static const line = Color(0xFFE6E6E3); // Hairline borders and dividers
  static const primary = Color(0xFFEB1700); // CampusKart red accent
  static const primaryDark = Color(0xFFC21300); // Pressed / darker accent
  static const primarySoft = Color(0xFFFFF0EE); // Soft accent surface

  // Semantic tones (always paired with text/icon for accessibility)
  static const success = Color(0xFF145A43);
  static const successSoft = Color(0xFFE7F3EE);
  static const warning = Color(0xFF8A5600);
  static const warningSoft = Color(0xFFFDF3DF);
  static const danger = Color(0xFFB42318);
  static const dangerSoft = Color(0xFFFDECEC);
  static const info = Color(0xFF1F4E79);
  static const infoSoft = Color(0xFFEBF2F9);
}

abstract final class KartRadii {
  static const xs = 8.0;
  static const sm = 10.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 20.0;
  static const sheet = 24.0;
  static const pill = 999.0;
}

/// Muted, produce- and stationery-inspired surface tints for category tiles.
/// Keeps Home visually scannable without neon colors or emoji.
({Color background, Color foreground}) kartCategoryTint(String categoryName) =>
    switch (categoryName.trim().toLowerCase()) {
      'vegetables' => (
        background: const Color(0xFFEAF4EE),
        foreground: const Color(0xFF1F6E43),
      ),
      'fruits' => (
        background: const Color(0xFFFDF0ED),
        foreground: const Color(0xFFC03A2B),
      ),
      'groceries' => (
        background: const Color(0xFFFBF3E4),
        foreground: const Color(0xFF9A6500),
      ),
      'beverages' => (
        background: const Color(0xFFF3EFEA),
        foreground: const Color(0xFF6B4F3A),
      ),
      'stationery' => (
        background: const Color(0xFFECF2FA),
        foreground: const Color(0xFF28558F),
      ),
      'office supplies' => (
        background: const Color(0xFFF0EFF7),
        foreground: const Color(0xFF53488F),
      ),
      _ => (background: KartColors.primarySoft, foreground: KartColors.primary),
    };

abstract final class KartSpacing {
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 20.0;
  static const xxl = 24.0;
  static const xxxl = 32.0;
}

ThemeData buildCampusKartTheme() {
  final scheme =
      ColorScheme.fromSeed(
        seedColor: KartColors.primary,
        brightness: Brightness.light,
        surface: KartColors.surface,
      ).copyWith(
        primary: KartColors.primary,
        onPrimary: Colors.white,
        primaryContainer: KartColors.primarySoft,
        onPrimaryContainer: KartColors.primaryDark,
        secondary: KartColors.ink,
        onSecondary: Colors.white,
        secondaryContainer: KartColors.subtle,
        onSecondaryContainer: KartColors.ink,
        surface: KartColors.surface,
        surfaceContainerHighest: KartColors.subtle,
        onSurface: KartColors.ink,
        onSurfaceVariant: KartColors.muted,
        outline: KartColors.line,
        outlineVariant: KartColors.line,
        error: KartColors.danger,
        onError: Colors.white,
      );

  const font = 'CampusSans';

  return ThemeData(
    useMaterial3: true,
    fontFamily: font,
    colorScheme: scheme,
    scaffoldBackgroundColor: KartColors.canvas,
    dividerColor: KartColors.line,
    textTheme: const TextTheme().apply(
      fontFamily: font,
      bodyColor: KartColors.ink,
      displayColor: KartColors.ink,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: KartColors.surface,
      foregroundColor: KartColors.ink,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleSpacing: 16,
      titleTextStyle: TextStyle(
        fontFamily: font,
        color: KartColors.ink,
        fontSize: 18,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.35,
      ),
      iconTheme: IconThemeData(color: KartColors.ink, size: 22),
      actionsIconTheme: IconThemeData(color: KartColors.ink, size: 22),
      shape: Border(bottom: BorderSide(color: KartColors.line, width: 0.75)),
    ),
    cardTheme: CardThemeData(
      color: KartColors.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(KartRadii.lg),
        side: const BorderSide(color: KartColors.line, width: 1),
      ),
    ),
    dividerTheme: const DividerThemeData(
      color: KartColors.line,
      thickness: 1,
      space: 1,
    ),
    drawerTheme: const DrawerThemeData(
      backgroundColor: KartColors.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      width: 296,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.only(
          topRight: Radius.circular(KartRadii.xl),
          bottomRight: Radius.circular(KartRadii.xl),
        ),
      ),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: KartColors.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      showDragHandle: true,
      dragHandleColor: KartColors.line,
      dragHandleSize: Size(40, 4),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(KartRadii.sheet),
        ),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: KartColors.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(KartRadii.xl),
        side: const BorderSide(color: KartColors.line, width: 1),
      ),
      titleTextStyle: const TextStyle(
        fontFamily: font,
        color: KartColors.ink,
        fontSize: 18,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.3,
      ),
      contentTextStyle: const TextStyle(
        fontFamily: font,
        color: KartColors.muted,
        fontSize: 14,
        height: 1.45,
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: KartColors.ink,
      contentTextStyle: const TextStyle(
        fontFamily: font,
        color: Colors.white,
        fontSize: 13.5,
        fontWeight: FontWeight.w600,
        height: 1.35,
      ),
      actionTextColor: const Color(0xFFFF8F82),
      elevation: 0,
      insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(KartRadii.md),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: KartColors.subtle,
      selectedColor: KartColors.ink,
      disabledColor: KartColors.subtle.withValues(alpha: 0.6),
      side: BorderSide.none,
      showCheckmark: false,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(KartRadii.pill),
      ),
      labelStyle: const TextStyle(
        fontFamily: font,
        fontSize: 13,
        fontWeight: FontWeight.w700,
        color: KartColors.ink,
      ),
      secondaryLabelStyle: const TextStyle(
        fontFamily: font,
        fontSize: 13,
        fontWeight: FontWeight.w700,
        color: Colors.white,
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: KartColors.primary,
        foregroundColor: Colors.white,
        disabledBackgroundColor: KartColors.subtle,
        disabledForegroundColor: KartColors.muted,
        elevation: 0,
        minimumSize: const Size(0, 48),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(KartRadii.md),
        ),
        textStyle: const TextStyle(
          fontFamily: font,
          fontSize: 14.5,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.1,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: KartColors.ink,
        side: const BorderSide(color: KartColors.line, width: 1.2),
        minimumSize: const Size(0, 48),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(KartRadii.md),
        ),
        textStyle: const TextStyle(
          fontFamily: font,
          fontSize: 14.5,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.1,
        ),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: KartColors.primary,
        minimumSize: const Size(0, 44),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(KartRadii.sm),
        ),
        textStyle: const TextStyle(
          fontFamily: font,
          fontSize: 14,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: KartColors.ink,
      foregroundColor: Colors.white,
      elevation: 0,
      focusElevation: 0,
      hoverElevation: 0,
      highlightElevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(KartRadii.pill),
      ),
      extendedTextStyle: const TextStyle(
        fontFamily: font,
        fontSize: 14,
        fontWeight: FontWeight.w700,
      ),
    ),
    listTileTheme: const ListTileThemeData(
      iconColor: KartColors.ink,
      textColor: KartColors.ink,
      contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: KartColors.primary,
      linearTrackColor: KartColors.subtle,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: KartColors.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      labelStyle: const TextStyle(
        color: KartColors.muted,
        fontSize: 14,
        fontWeight: FontWeight.w500,
        fontFamily: font,
      ),
      hintStyle: const TextStyle(
        color: KartColors.muted,
        fontSize: 14,
        fontFamily: font,
      ),
      helperStyle: const TextStyle(
        color: KartColors.muted,
        fontSize: 12,
        fontFamily: font,
      ),
      errorStyle: const TextStyle(
        color: KartColors.danger,
        fontSize: 12,
        fontWeight: FontWeight.w600,
        fontFamily: font,
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(KartRadii.md),
        borderSide: const BorderSide(color: KartColors.line),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(KartRadii.md),
        borderSide: const BorderSide(color: KartColors.line),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(KartRadii.md),
        borderSide: const BorderSide(color: KartColors.ink, width: 1.4),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(KartRadii.md),
        borderSide: const BorderSide(color: KartColors.danger),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(KartRadii.md),
        borderSide: const BorderSide(color: KartColors.danger, width: 1.4),
      ),
    ),
  );
}
