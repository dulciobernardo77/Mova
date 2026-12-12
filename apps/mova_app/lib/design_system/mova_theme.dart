import 'package:flutter/material.dart';

/// MOVA brand tokens. Black canvas, lime accent, dark premium surfaces.
class MovaColors {
  const MovaColors._();

  static const Color ink = Color(0xFF0A0A0A);
  static const Color surface = Color(0xFF141414);
  static const Color surfaceHigh = Color(0xFF1D1D1F);
  static const Color stroke = Color(0xFF2B2B2E);
  static const Color lime = Color(0xFFC7F436);
  static const Color limeDim = Color(0xFF9BC22A);
  static const Color textPrimary = Color(0xFFF4F4F5);
  static const Color textSecondary = Color(0xFF9CA0A6);
  static const Color danger = Color(0xFFFF5C5C);
  static const Color success = Color(0xFF4ADE80);
}

class MovaTheme {
  const MovaTheme._();

  static const ColorScheme _scheme = ColorScheme(
    brightness: Brightness.dark,
    primary: MovaColors.lime,
    onPrimary: MovaColors.ink,
    secondary: MovaColors.limeDim,
    onSecondary: MovaColors.ink,
    error: MovaColors.danger,
    onError: MovaColors.ink,
    surface: MovaColors.surface,
    onSurface: MovaColors.textPrimary,
  );

  static ThemeData dark() {
    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: _scheme,
    );

    final textTheme = base.textTheme
        .apply(
          bodyColor: MovaColors.textPrimary,
          displayColor: MovaColors.textPrimary,
        )
        .copyWith(
          displaySmall: base.textTheme.displaySmall?.copyWith(
            fontWeight: FontWeight.w800,
            letterSpacing: -1.2,
          ),
          headlineMedium: base.textTheme.headlineMedium?.copyWith(
            fontWeight: FontWeight.w800,
            letterSpacing: -0.8,
          ),
          titleLarge: base.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w700,
            letterSpacing: -0.3,
          ),
          bodyMedium: base.textTheme.bodyMedium?.copyWith(height: 1.45),
          labelLarge: base.textTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.w700,
            letterSpacing: 0.2,
          ),
        );

    return base.copyWith(
      scaffoldBackgroundColor: MovaColors.ink,
      canvasColor: MovaColors.ink,
      textTheme: textTheme,
      dividerColor: MovaColors.stroke,
      appBarTheme: const AppBarTheme(
        backgroundColor: MovaColors.ink,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: MovaColors.surface,
        hintStyle: const TextStyle(color: MovaColors.textSecondary),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
        border: _inputBorder(MovaColors.stroke),
        enabledBorder: _inputBorder(MovaColors.stroke),
        focusedBorder: _inputBorder(MovaColors.lime),
        errorBorder: _inputBorder(MovaColors.danger),
        focusedErrorBorder: _inputBorder(MovaColors.danger),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: MovaColors.lime,
          foregroundColor: MovaColors.ink,
          minimumSize: const Size.fromHeight(54),
          textStyle: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.2,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: MovaColors.lime,
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: MovaColors.surface,
        indicatorColor: MovaColors.lime.withValues(alpha: 0.16),
        surfaceTintColor: Colors.transparent,
        height: 68,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 11,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? MovaColors.lime : MovaColors.textSecondary,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            size: 22,
            color: selected ? MovaColors.lime : MovaColors.textSecondary,
          );
        }),
      ),
      snackBarTheme: const SnackBarThemeData(
        backgroundColor: MovaColors.surfaceHigh,
        contentTextStyle: TextStyle(color: MovaColors.textPrimary),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  static OutlineInputBorder _inputBorder(Color color) {
    return OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: BorderSide(color: color, width: 1.2),
    );
  }
}
