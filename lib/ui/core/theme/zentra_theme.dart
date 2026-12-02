import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class ZentraColors {
  ZentraColors._();

  // Brand & semantic accents — restrained, editorial fintech palette
  static const Color ink = Color(0xFF18181B);
  static const Color alabaster = Color(0xFFF4F4F5);
  static const Color emerald = Color(0xFF15803D);
  static const Color emeraldLight = Color(0xFF22C55E);
  static const Color income = Color(0xFF15803D);
  static const Color incomeDark = Color(0xFF4ADE80);
  static const Color expense = Color(0xFFDC2626);
  static const Color expenseDark = Color(0xFFF87171);
  static const Color warning = Color(0xFFB45309);
  static const Color indigo = Color(0xFF3730A3);

  // Neutral editorial surfaces
  static const Color lightBg = Color(0xFFF6F6F4);
  static const Color lightCard = Color(0xFFFFFFFF);
  static const Color lightSubtle = Color(0xFFEEEEEC);
  static const Color lightBorder = Color(0xFFE4E4E7);

  static const Color darkBg = Color(0xFF0A0A0C);
  static const Color darkCard = Color(0xFF141417);
  static const Color darkSubtle = Color(0xFF1E1E22);
  static const Color darkBorder = Color(0xFF27272A);
}

class ZentraTheme {
  ZentraTheme._();

  static ThemeData light() {
    const scheme = ColorScheme.light(
      primary: ZentraColors.ink,
      onPrimary: Colors.white,
      primaryContainer: Color(0xFFE4E4E7),
      onPrimaryContainer: ZentraColors.ink,
      secondary: ZentraColors.emerald,
      onSecondary: Colors.white,
      secondaryContainer: Color(0xFFDCFCE7),
      onSecondaryContainer: Color(0xFF14532D),
      error: ZentraColors.expense,
      surface: ZentraColors.lightCard,
      onSurface: Color(0xFF18181B),
      onSurfaceVariant: Color(0xFF71717A),
      outline: ZentraColors.lightBorder,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: ZentraColors.lightBg,
      dividerTheme: const DividerThemeData(
        color: ZentraColors.lightBorder,
        thickness: 1,
        space: 1,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: ZentraColors.lightBg,
        foregroundColor: Color(0xFF18181B),
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        systemOverlayStyle: SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.dark,
          statusBarBrightness: Brightness.light,
        ),
        titleTextStyle: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w700,
          color: Color(0xFF18181B),
          letterSpacing: -0.5,
        ),
      ),
      cardTheme: CardThemeData(
        color: ZentraColors.lightCard,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: ZentraColors.lightBorder),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: ZentraColors.lightCard,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: ZentraColors.lightBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: ZentraColors.lightBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: ZentraColors.ink, width: 1.4),
        ),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 64,
        backgroundColor: ZentraColors.lightCard,
        surfaceTintColor: Colors.transparent,
        indicatorColor: Colors.transparent,
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            size: 22,
            color: selected ? ZentraColors.ink : const Color(0xFF71717A),
          );
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 11,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? ZentraColors.ink : const Color(0xFF71717A),
          );
        }),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: ZentraColors.lightCard,
        selectedColor: ZentraColors.ink,
        checkmarkColor: Colors.white,
        side: const BorderSide(color: ZentraColors.lightBorder),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        labelStyle: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500),
      ),
    );
  }

  static ThemeData dark() {
    const scheme = ColorScheme.dark(
      primary: ZentraColors.alabaster,
      onPrimary: Color(0xFF09090B),
      primaryContainer: Color(0xFF27272A),
      onPrimaryContainer: ZentraColors.alabaster,
      secondary: ZentraColors.emeraldLight,
      onSecondary: Color(0xFF052E16),
      secondaryContainer: Color(0xFF14532D),
      onSecondaryContainer: Color(0xFFBBF7D0),
      error: ZentraColors.expenseDark,
      surface: ZentraColors.darkCard,
      onSurface: Color(0xFFF4F4F5),
      onSurfaceVariant: Color(0xFFA1A1AA),
      outline: ZentraColors.darkBorder,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: ZentraColors.darkBg,
      dividerTheme: const DividerThemeData(
        color: ZentraColors.darkBorder,
        thickness: 1,
        space: 1,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: ZentraColors.darkBg,
        foregroundColor: Color(0xFFF4F4F5),
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        systemOverlayStyle: SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.light,
          statusBarBrightness: Brightness.dark,
        ),
        titleTextStyle: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w700,
          color: Color(0xFFF4F4F5),
          letterSpacing: -0.5,
        ),
      ),
      cardTheme: CardThemeData(
        color: ZentraColors.darkCard,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: ZentraColors.darkBorder),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: ZentraColors.darkCard,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: ZentraColors.darkBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: ZentraColors.darkBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide:
              const BorderSide(color: ZentraColors.alabaster, width: 1.4),
        ),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 64,
        backgroundColor: ZentraColors.darkCard,
        surfaceTintColor: Colors.transparent,
        indicatorColor: Colors.transparent,
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            size: 22,
            color:
                selected ? ZentraColors.alabaster : const Color(0xFF71717A),
          );
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 11,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color:
                selected ? ZentraColors.alabaster : const Color(0xFF71717A),
          );
        }),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: ZentraColors.darkCard,
        selectedColor: ZentraColors.alabaster,
        checkmarkColor: ZentraColors.ink,
        side: const BorderSide(color: ZentraColors.darkBorder),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        labelStyle: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500),
      ),
    );
  }
}
