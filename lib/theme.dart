import 'package:flutter/material.dart';

// The icon's colours, from tool/app_icon/pancakes.py. Change both together.
const _syrup = Color(0xFFAC5216);
const _syrupDark = Color(0xFF8F3D10);
const _syrupShine = Color(0xFFFFB350);
const _butter = Color(0xFFFFD564);
const _wall = Color(0xFF93CFC9);
const _cloth = Color(0xFFEE7A55);
const _clothStripe = Color(0xFFFFF0D2);
const _plate = Color(0xFFFFFAF0);
const _outline = Color(0xFF4A200C);

/// The wall with the light off.
const _wallDark = Color(0xFF2C7973);

/// Behind everything, and the launch screen (`page` in colors.xml).
Color pageColor(Brightness brightness) =>
    brightness == Brightness.dark ? const Color(0xFF2E1409) : _plate;

ThemeData appTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final seeded = ColorScheme.fromSeed(
    seedColor: _syrup,
    brightness: brightness,
  );
  final colors = dark
      ? seeded.copyWith(
          primary: _syrupShine,
          onPrimary: _outline,
          primaryContainer: _syrupDark,
          onPrimaryContainer: _clothStripe,
          secondary: _cloth,
          onSecondary: _outline,
          secondaryContainer: _cloth,
          onSecondaryContainer: _outline,
          surface: pageColor(brightness),
          onSurface: _clothStripe,
          onSurfaceVariant: const Color(0xFFE6C9A2),
          outline: const Color(0xFFB08A68),
          outlineVariant: const Color(0xFF7A4A2E),
          surfaceContainerLow: const Color(0xFF3A1A0C),
          surfaceContainer: const Color(0xFF42200F),
          surfaceContainerHigh: const Color(0xFF4F2814),
          surfaceContainerHighest: const Color(0xFF5E321B),
        )
      : seeded.copyWith(
          primary: _syrup,
          onPrimary: _plate,
          primaryContainer: _butter,
          onPrimaryContainer: _outline,
          secondary: const Color(0xFFB9452F),
          onSecondary: _plate,
          secondaryContainer: _cloth,
          onSecondaryContainer: _outline,
          surface: pageColor(brightness),
          onSurface: _outline,
          onSurfaceVariant: const Color(0xFF7A4A2E),
          outline: const Color(0xFF9A7354),
          outlineVariant: const Color(0xFFE6C98F),
          surfaceContainerLow: const Color(0xFFFFF6E3),
          surfaceContainer: _clothStripe,
          surfaceContainerHigh: const Color(0xFFFCE9C4),
          surfaceContainerHighest: const Color(0xFFF8E0B2),
        );
  final onBar = dark ? _plate : _outline;
  return ThemeData(
    colorScheme: colors,
    appBarTheme: AppBarTheme(
      backgroundColor: dark ? _wallDark : _wall,
      foregroundColor: onBar,
      // The same colour when the page scrolls under it.
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
    ),
    // Tabs are in the app bar.
    tabBarTheme: TabBarThemeData(
      labelColor: onBar,
      unselectedLabelColor: onBar.withValues(alpha: 0.8),
      indicatorColor: onBar,
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: colors.primary,
      foregroundColor: colors.onPrimary,
    ),
  );
}
