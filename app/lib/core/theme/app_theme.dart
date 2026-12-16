import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';

/// Design tokens mapped from D:\ubtpay\src\styles.css and README.md.
class UbtColors {
  // Primary blue & brand gradients
  static const primary = Color(0xFF0057FF);
  static const primaryDeep = Color(0xFF1E3A8A);
  static const primaryDark = Color(0xFF3B82F6);
  static const primarySoftLight = Color(0xFFEAF1FF);
  static const primarySoftDark = Color(0xFF1F2D54);

  // Secondary slate
  static const secondary = Color(0xFF1E293B);
  static const secondaryDark = Color(0xFF28354D);

  // Accent green (cashback & success)
  static const accent = Color(0xFF00C853);
  static const accentDeep = Color(0xFF059669);
  static const accentSoftLight = Color(0xFFE6FAEE);
  static const accentSoftDark = Color(0xFF163A2B);

  // Semantic
  static const warning = Color(0xFFF59E0B);
  static const warningSoft = Color(0xFFFEF3C7);
  static const destructive = Color(0xFFDC2626);
  static const destructiveSoft = Color(0xFFFEE2E2);

  // Light surfaces
  static const bgLight = Color(0xFFF3F6FB);
  static const surfaceLight = Color(0xFFFFFFFF);
  static const surfaceMutedLight = Color(0xFFF8FAFC);
  static const textLight = Color(0xFF0F172A);
  static const mutedTextLight = Color(0xFF64748B);
  static const borderLight = Color(0xFFE2E8F0);

  // Dark surfaces
  static const bgDark = Color(0xFF090F1D);
  static const surfaceDark = Color(0xFF111A2E);
  static const surfaceMutedDark = Color(0xFF16223A);
  static const textDark = Color(0xFFF1F5F9);
  static const mutedTextDark = Color(0xFF94A3B8);
  static const borderDark = Color(0xFF1E293B);

  static const brandGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF0B1E54), Color(0xFF0057FF), Color(0xFF1D4ED8)],
  );

  static const accentGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF059669), Color(0xFF10B981)],
  );
}

class UbtTheme {
  static TextTheme _buildTextTheme(
    TextTheme base,
    Color textColor,
    Color mutedColor,
  ) {
    // Offline-safe: GoogleFonts resolves font family names without crashing offline.
    String? sansFamily;
    String? displayFamily;
    try {
      sansFamily = GoogleFonts.dmSans().fontFamily;
      displayFamily = GoogleFonts.plusJakartaSans().fontFamily;
    } catch (_) {
      sansFamily = null;
      displayFamily = null;
    }

    final sans = sansFamily != null ? base.apply(fontFamily: sansFamily) : base;

    TextStyle displayStyle(TextStyle? style) {
      final s = style ?? const TextStyle();
      return displayFamily != null ? s.copyWith(fontFamily: displayFamily) : s;
    }

    return sans.copyWith(
      displayLarge: displayStyle(sans.displayLarge).copyWith(
        fontWeight: FontWeight.w800,
        letterSpacing: -0.6,
        color: textColor,
      ),
      displayMedium: displayStyle(sans.displayMedium).copyWith(
        fontWeight: FontWeight.w800,
        letterSpacing: -0.4,
        color: textColor,
      ),
      headlineMedium: displayStyle(sans.headlineMedium).copyWith(
        fontWeight: FontWeight.w700,
        letterSpacing: -0.3,
        color: textColor,
      ),
      titleLarge: displayStyle(
        sans.titleLarge,
      ).copyWith(fontWeight: FontWeight.w700, color: textColor),
      titleMedium: sans.titleMedium?.copyWith(
        fontWeight: FontWeight.w600,
        color: textColor,
      ),
      bodyLarge: sans.bodyLarge?.copyWith(color: textColor),
      bodyMedium: sans.bodyMedium?.copyWith(color: textColor),
      bodySmall: sans.bodySmall?.copyWith(color: mutedColor),
      labelSmall: sans.labelSmall?.copyWith(color: mutedColor),
    );
  }

  static ThemeData light() {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: UbtColors.primary,
      brightness: Brightness.light,
      primary: UbtColors.primary,
      onPrimary: Colors.white,
      secondary: UbtColors.secondary,
      onSecondary: Colors.white,
      tertiary: UbtColors.accent,
      onTertiary: const Color(0xFF072B17),
      surface: UbtColors.surfaceLight,
      onSurface: UbtColors.textLight,
      error: UbtColors.destructive,
      onError: Colors.white,
    );

    final base = ThemeData(useMaterial3: true, colorScheme: colorScheme);
    return base.copyWith(
      scaffoldBackgroundColor: UbtColors.bgLight,
      textTheme: _buildTextTheme(
        base.textTheme,
        UbtColors.textLight,
        UbtColors.mutedTextLight,
      ),
      cardTheme: CardThemeData(
        color: UbtColors.surfaceLight,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: UbtColors.borderLight),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: UbtColors.surfaceLight,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: UbtColors.borderLight),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: UbtColors.borderLight),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: UbtColors.primary, width: 1.6),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 46),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          side: const BorderSide(color: UbtColors.borderLight),
        ),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: UbtColors.surfaceLight,
        foregroundColor: UbtColors.textLight,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        toolbarHeight: 62,
        shape: Border(bottom: BorderSide(color: UbtColors.borderLight)),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: UbtColors.surfaceLight,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        height: 68,
        indicatorColor: UbtColors.primarySoftLight,
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final active = states.contains(WidgetState.selected);
          return IconThemeData(
            color: active ? UbtColors.primary : UbtColors.mutedTextLight,
          );
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final active = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 11.5,
            fontWeight: active ? FontWeight.w700 : FontWeight.w500,
            color: active ? UbtColors.primary : UbtColors.mutedTextLight,
          );
        }),
      ),
      navigationRailTheme: const NavigationRailThemeData(
        backgroundColor: UbtColors.surfaceLight,
        indicatorColor: UbtColors.primarySoftLight,
        selectedIconTheme: IconThemeData(color: UbtColors.primary),
        unselectedIconTheme: IconThemeData(color: UbtColors.mutedTextLight),
        selectedLabelTextStyle: TextStyle(
          color: UbtColors.primary,
          fontWeight: FontWeight.w700,
          fontSize: 13,
        ),
        unselectedLabelTextStyle: TextStyle(
          color: UbtColors.mutedTextLight,
          fontWeight: FontWeight.w500,
          fontSize: 13,
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          side: const WidgetStatePropertyAll(
            BorderSide(color: UbtColors.borderLight),
          ),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: UbtColors.surfaceMutedLight,
        selectedColor: UbtColors.primarySoftLight,
        side: const BorderSide(color: UbtColors.borderLight),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      dividerTheme: const DividerThemeData(
        color: UbtColors.borderLight,
        thickness: 1,
      ),
    );
  }

  static ThemeData dark() {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: UbtColors.primaryDark,
      brightness: Brightness.dark,
      primary: UbtColors.primaryDark,
      onPrimary: const Color(0xFF0A142D),
      secondary: UbtColors.secondaryDark,
      onSecondary: UbtColors.textDark,
      tertiary: UbtColors.accent,
      onTertiary: const Color(0xFF072B17),
      surface: UbtColors.surfaceDark,
      onSurface: UbtColors.textDark,
      error: const Color(0xFFF87171),
      onError: const Color(0xFF280909),
    );

    final base = ThemeData(useMaterial3: true, colorScheme: colorScheme);
    return base.copyWith(
      scaffoldBackgroundColor: UbtColors.bgDark,
      textTheme: _buildTextTheme(
        base.textTheme,
        UbtColors.textDark,
        UbtColors.mutedTextDark,
      ),
      cardTheme: CardThemeData(
        color: UbtColors.surfaceDark,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: UbtColors.borderDark),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: UbtColors.surfaceDark,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: UbtColors.borderDark),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: UbtColors.borderDark),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(
            color: UbtColors.primaryDark,
            width: 1.6,
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 46),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          side: const BorderSide(color: UbtColors.borderDark),
        ),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: UbtColors.surfaceDark,
        foregroundColor: UbtColors.textDark,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        toolbarHeight: 62,
        shape: Border(bottom: BorderSide(color: UbtColors.borderDark)),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: UbtColors.surfaceDark,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        height: 68,
        indicatorColor: UbtColors.primarySoftDark,
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final active = states.contains(WidgetState.selected);
          return IconThemeData(
            color: active ? UbtColors.primaryDark : UbtColors.mutedTextDark,
          );
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final active = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 11.5,
            fontWeight: active ? FontWeight.w700 : FontWeight.w500,
            color: active ? UbtColors.primaryDark : UbtColors.mutedTextDark,
          );
        }),
      ),
      navigationRailTheme: const NavigationRailThemeData(
        backgroundColor: UbtColors.surfaceDark,
        indicatorColor: UbtColors.primarySoftDark,
        selectedIconTheme: IconThemeData(color: UbtColors.primaryDark),
        unselectedIconTheme: IconThemeData(color: UbtColors.mutedTextDark),
        selectedLabelTextStyle: TextStyle(
          color: UbtColors.primaryDark,
          fontWeight: FontWeight.w700,
          fontSize: 13,
        ),
        unselectedLabelTextStyle: TextStyle(
          color: UbtColors.mutedTextDark,
          fontWeight: FontWeight.w500,
          fontSize: 13,
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          side: const WidgetStatePropertyAll(
            BorderSide(color: UbtColors.borderDark),
          ),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: UbtColors.surfaceMutedDark,
        selectedColor: UbtColors.primarySoftDark,
        side: const BorderSide(color: UbtColors.borderDark),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      dividerTheme: const DividerThemeData(
        color: UbtColors.borderDark,
        thickness: 1,
      ),
    );
  }
}
