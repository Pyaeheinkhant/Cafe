// Hallmark v2 · app screens · BrewFlow brand · green field, cream paper.
// Critique: prioritise ordering; use typography and space over decoration.

import 'package:flutter/material.dart';

abstract final class CafeTheme {
  static const green = Color(0xff123f32);
  static const cream = Color(0xfff7f5ef);
  static const gold = Color(0xffb88b48);
  static const paper = Color(0xfffffdf8);
  static const ink = Color(0xff23382e);
  static const muted = Color(0xff58675e);
  static const rule = Color(0xffd8dfd5);
  static const sage = Color(0xffe5efdc);
  static const onGreen = Color(0xfff3f7ed);
  static const transparent = Colors.transparent;

  static ThemeData get light {
    final scheme = ColorScheme.fromSeed(
      seedColor: green,
      primary: green,
      onPrimary: paper,
      secondary: const Color(0xff806039),
      surface: paper,
      onSurface: ink,
      outline: muted,
      outlineVariant: rule,
    );
    final base = ThemeData(useMaterial3: true, colorScheme: scheme);
    final text = base.textTheme.apply(bodyColor: ink, displayColor: green);
    return base.copyWith(
      scaffoldBackgroundColor: cream,
      visualDensity: VisualDensity.standard,
      textTheme: text.copyWith(
        headlineLarge: const TextStyle(
          fontSize: 34,
          height: 1.15,
          fontWeight: FontWeight.w700,
          letterSpacing: -1,
          color: green,
        ),
        headlineSmall: const TextStyle(
          fontSize: 26,
          height: 1.2,
          fontWeight: FontWeight.w700,
          letterSpacing: -.6,
          color: green,
        ),
        titleLarge: const TextStyle(
          fontSize: 21,
          height: 1.3,
          fontWeight: FontWeight.w700,
          color: green,
        ),
        titleMedium: const TextStyle(
          fontSize: 16,
          height: 1.4,
          fontWeight: FontWeight.w600,
          color: green,
        ),
        bodyLarge: const TextStyle(fontSize: 16, height: 1.5, color: ink),
        bodyMedium: const TextStyle(
          fontSize: 14,
          height: 1.5,
          color: ink,
          fontFeatures: [FontFeature.tabularFigures()],
        ),
        bodySmall: const TextStyle(fontSize: 12, height: 1.4, color: muted),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: cream,
        foregroundColor: green,
        surfaceTintColor: transparent,
        centerTitle: false,
        toolbarHeight: 72,
        titleTextStyle: TextStyle(
          fontSize: 23,
          fontWeight: FontWeight.w700,
          letterSpacing: -.8,
          color: green,
        ),
      ),
      cardTheme: CardThemeData(
        color: paper,
        elevation: 0,
        margin: const EdgeInsets.only(bottom: 16),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: rule),
        ),
        clipBehavior: Clip.antiAlias,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: paper,
        floatingLabelStyle: const TextStyle(
          color: green,
          fontWeight: FontWeight.w600,
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 18,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: muted),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: muted),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: green, width: 2),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 52),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(48, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(minimumSize: const Size(48, 48)),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 80,
        backgroundColor: paper,
        indicatorColor: sage,
        surfaceTintColor: transparent,
        elevation: 0,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => TextStyle(
            fontSize: 12,
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w700
                : FontWeight.w500,
            color: green,
          ),
        ),
      ),
      listTileTheme: const ListTileThemeData(
        contentPadding: EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        iconColor: green,
        minVerticalPadding: 12,
      ),
      chipTheme: base.chipTheme.copyWith(
        side: BorderSide.none,
        backgroundColor: sage,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
      dividerTheme: const DividerThemeData(color: rule, space: 24),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: green,
        contentTextStyle: const TextStyle(color: onGreen, fontSize: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }
}
