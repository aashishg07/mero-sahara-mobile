import 'package:flutter/material.dart';

/// Palette. Gold is decorative only (fails contrast as text on cream).
class C {
  static const primary = Color(0xFF914F60);
  static const primaryDark = Color(0xFF713B4A);
  static const rose = Color(0xFFF3E7E9);
  static const cream = Color(0xFFFAF6F0);
  static const ink = Color(0xFF302A2B);
  static const gold = Color(0xFFD6A66B);
  static const muted = Color(0xFF6E6567); // 5.3:1 on cream
  static const line = Color(0xFFE8DFE0);
  static const ok = Color(0xFF2F6E49);
  static const warn = Color(0xFF8A5A00);
  static const danger = Color(0xFFB3261E);
}

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: C.primary,
    brightness: Brightness.light,
  ).copyWith(
    primary: C.primary,
    onPrimary: Colors.white,
    primaryContainer: C.rose,
    onPrimaryContainer: C.primaryDark,
    secondary: C.primaryDark,
    surface: C.cream,
    onSurface: C.ink,
    error: C.danger,
    outlineVariant: C.line,
  );
  const radius = BorderRadius.all(Radius.circular(14));
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: C.cream,
    fontFamily: 'Roboto',
    fontFamilyFallback: const ['Noto Sans Devanagari'],
    textTheme: const TextTheme(
      headlineSmall: TextStyle(fontWeight: FontWeight.w700, color: C.ink),
      titleLarge: TextStyle(fontWeight: FontWeight.w700, color: C.ink),
      titleMedium: TextStyle(fontWeight: FontWeight.w600, color: C.ink),
      bodyLarge: TextStyle(color: C.ink, height: 1.35),
      bodyMedium: TextStyle(color: C.ink, height: 1.35),
      bodySmall: TextStyle(color: C.muted),
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: C.cream,
      foregroundColor: C.ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle:
          TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: C.ink),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: ButtonStyle(
        minimumSize: const WidgetStatePropertyAll(Size.fromHeight(52)),
        shape: const WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: radius)),
        textStyle: const WidgetStatePropertyAll(
            TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
        backgroundColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.disabled)
                ? C.line
                : s.contains(WidgetState.pressed)
                    ? C.primaryDark
                    : C.primary),
        foregroundColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.disabled) ? C.muted : Colors.white),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(52),
        foregroundColor: C.primary,
        side: const BorderSide(color: C.primary),
        shape: const RoundedRectangleBorder(borderRadius: radius),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: C.primary),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: OutlineInputBorder(
          borderRadius: radius, borderSide: const BorderSide(color: C.line)),
      enabledBorder: OutlineInputBorder(
          borderRadius: radius, borderSide: const BorderSide(color: C.line)),
      focusedBorder: OutlineInputBorder(
          borderRadius: radius,
          borderSide: const BorderSide(color: C.primary, width: 2)),
      errorBorder: OutlineInputBorder(
          borderRadius: radius, borderSide: const BorderSide(color: C.danger)),
      focusedErrorBorder: OutlineInputBorder(
          borderRadius: radius,
          borderSide: const BorderSide(color: C.danger, width: 2)),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Colors.white,
      indicatorColor: C.rose,
      surfaceTintColor: Colors.transparent,
      iconTheme: WidgetStateProperty.resolveWith((s) => IconThemeData(
          color: s.contains(WidgetState.selected) ? C.primary : C.muted)),
      labelTextStyle: WidgetStateProperty.resolveWith((s) => TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: s.contains(WidgetState.selected) ? C.primary : C.muted)),
    ),
    dividerTheme: const DividerThemeData(color: C.line, space: 1, thickness: 1),
    listTileTheme: const ListTileThemeData(
        contentPadding: EdgeInsets.symmetric(horizontal: 4)),
    snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: C.ink,
        contentTextStyle: TextStyle(color: Colors.white)),
    progressIndicatorTheme: const ProgressIndicatorThemeData(color: C.primary),
  );
}
