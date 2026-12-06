import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Sistem tema terpusat **farlean-lms Design System** (`design.md`):
/// - **Light Mode:** Sky palette (`#0EA5E9`, `#075985`, `#BAE6FD`, `#E0F2FE`, `#082F49`)
///   dengan permukaan kartu baca/form putih bersih (`#FFFFFF` / `#F8FCFF`) berstandar WCAG 2.2 AA.
/// - **Dark Mode:** Deep Sky-Slate Glass (`#041E30`, `#082F49`, `#0C3B5E`, `#38BDF8`, `#E0F2FE`).
/// - **Typography:** Condensed UI (`Roboto Condensed`, fallback `'Arial Narrow'`, `'sans-serif'`,
///   bobot `300/400/500/700`, default `w500`, `letterSpacing: 0`).
class AppTheme {
  // ─── Typography (Condensed UI) ────────────────────────────
  static const String fontFamily = 'Roboto Condensed';
  static const List<String> fontFamilyFallback = [
    'Arial Narrow',
    'sans-serif',
  ];

  // ─── Spacing Scale (4/8/12/16/24/32/48) ───────────────────
  static const double spaceXs = 4;
  static const double spaceSm = 8;
  static const double spaceMd = 12;
  static const double spaceLg = 16;
  static const double spaceXl = 24;
  static const double spaceXxl = 32;
  static const double spaceSection = 48;

  // ─── Radius Scale (4/8/12 + Pill) ─────────────────────────
  static const double radiusSm = 4;
  static const double radiusMd = 8;
  static const double radiusLg = 12;
  static const double radiusGlass = 20;
  static const double radiusPill = 999;

  // ─── Brand Color Palette (Light Mode — Sky Direction) ─────
  static const Color primary = Color(0xFF0EA5E9); // Sky 500 (#0ea5e9)
  static const Color primaryStrong = Color(0xFF075985); // Sky 800 (#075985)
  static const Color primarySoft = Color(0xFFBAE6FD); // Sky 200 (#bae6fd)
  static const Color primaryLight = Color(0xFF38BDF8); // Sky 400
  static const Color primaryDark = primaryStrong; // Alias kompatibilitas (#075985)
  static const Color secondary = Color(0xFF0284C7); // Sky 600 harmonis

  static const Color background = Color(0xFFF0F9FF); // Sky 50 (#f0f9ff)
  static const Color surfaceSky = Color(0xFFE0F2FE); // Sky 100 (#e0f2fe)
  static const Color surfaceMuted = Color(0xFFBAE6FD); // Sky 200 (#bae6fd)
  static const Color surface = Color(0xFFFFFFFF); // Solid readable surface (#ffffff)
  static const Color surfaceTinted = Color(0xFFF8FCFF); // Crisp tinted card (#f8fcff)

  static const Color textPrimary = Color(0xFF082F49); // Sky 950 (#082f49)
  static const Color textSecondary = Color(0xFF075985); // Sky 800 (#075985)
  static const Color border = Color(0xFF7CB7D8); // Border tegas berbasis #075985 di atas permukaan terang
  static const Color borderStrong = Color(0xFF075985); // Strong border (#075985)

  // Semantic Feedback (design.md)
  static const Color success = Color(0xFF16A34A); // #16A34A
  static const Color warning = Color(0xFFD97706); // #D97706
  static const Color danger = Color(0xFFDC2626); // #DC2626
  static const Color error = danger; // Alias kompatibilitas (#DC2626)

  // ─── Brand Color Palette (Dark Mode — Deep Sky-Slate Glass) ─
  static const Color backgroundDark = Color(0xFF041E30); // Deep Sky Abyss (#041E30)
  static const Color surfaceDark = Color(0xFF082F49); // Solid Dark Sky (#082F49)
  static const Color glassSurfaceDark = Color(0xFF0C3B5E); // Dark Glass Tint (#0C3B5E)
  static const Color surfaceVariantDark = Color(0xFF075985); // Muted Dark Sky (#075985)
  static const Color borderDark = Color(0xFF1D6FA3); // Crisp Sky-Slate Rim
  static const Color rimHighlightDark = Color(0xFF38BDF8); // Rim Highlight (#38BDF8)
  static const Color textPrimaryDark = Color(0xFFE0F2FE); // Bright Sky Text (#E0F2FE)
  static const Color textSecondaryDark = Color(0xFFBAE6FD); // Soft Sky Text (#BAE6FD)
  static const Color primaryDarkTheme = Color(0xFF38BDF8); // High-contrast Sky 400
  static const Color secondaryDarkTheme = Color(0xFF0EA5E9); // Sky 500
  static const Color errorDark = Color(0xFFF87171); // Readable Danger in Dark
  static const Color successDark = Color(0xFF4ADE80); // Readable Success in Dark
  static const Color warningDark = Color(0xFFFBBF24); // Readable Warning in Dark

  // Semantic adaptors based on BuildContext
  static bool isDark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;
  static Color surfaceColor(BuildContext context) =>
      Theme.of(context).colorScheme.surface;
  static Color backgroundColor(BuildContext context) =>
      Theme.of(context).scaffoldBackgroundColor;
  static Color textPrimaryColor(BuildContext context) =>
      Theme.of(context).colorScheme.onSurface;
  static Color textSecondaryColor(BuildContext context) =>
      isDark(context) ? textSecondaryDark : textSecondary;
  static Color borderColor(BuildContext context) =>
      isDark(context) ? borderDark : border;
  static Color cardColor(BuildContext context) =>
      Theme.of(context).cardTheme.color ?? surfaceColor(context);

  static TextTheme _buildCondensedTextTheme({
    required Color primaryText,
    required Color secondaryText,
  }) {
    const fallback = fontFamilyFallback;
    return TextTheme(
      displayLarge: TextStyle(
        fontFamily: fontFamily,
        fontFamilyFallback: fallback,
        color: primaryText,
        fontSize: 36,
        fontWeight: FontWeight.w700,
        letterSpacing: 0,
      ),
      headlineLarge: TextStyle(
        fontFamily: fontFamily,
        fontFamilyFallback: fallback,
        color: primaryText,
        fontSize: 28,
        fontWeight: FontWeight.w700,
        letterSpacing: 0,
      ),
      headlineMedium: TextStyle(
        fontFamily: fontFamily,
        fontFamilyFallback: fallback,
        color: primaryText,
        fontSize: 24,
        fontWeight: FontWeight.w700,
        letterSpacing: 0,
      ),
      headlineSmall: TextStyle(
        fontFamily: fontFamily,
        fontFamilyFallback: fallback,
        color: primaryText,
        fontSize: 20,
        fontWeight: FontWeight.w700,
        letterSpacing: 0,
      ),
      titleLarge: TextStyle(
        fontFamily: fontFamily,
        fontFamilyFallback: fallback,
        color: primaryText,
        fontSize: 19,
        fontWeight: FontWeight.w700,
        letterSpacing: 0,
      ),
      titleMedium: TextStyle(
        fontFamily: fontFamily,
        fontFamilyFallback: fallback,
        color: primaryText,
        fontSize: 16,
        fontWeight: FontWeight.w500,
        letterSpacing: 0,
      ),
      titleSmall: TextStyle(
        fontFamily: fontFamily,
        fontFamilyFallback: fallback,
        color: primaryText,
        fontSize: 14,
        fontWeight: FontWeight.w700,
        letterSpacing: 0,
      ),
      bodyLarge: TextStyle(
        fontFamily: fontFamily,
        fontFamilyFallback: fallback,
        color: primaryText,
        fontSize: 15,
        fontWeight: FontWeight.w400,
        letterSpacing: 0,
      ),
      bodyMedium: TextStyle(
        fontFamily: fontFamily,
        fontFamilyFallback: fallback,
        color: secondaryText,
        fontSize: 14,
        fontWeight: FontWeight.w400,
        letterSpacing: 0,
      ),
      bodySmall: TextStyle(
        fontFamily: fontFamily,
        fontFamilyFallback: fallback,
        color: secondaryText,
        fontSize: 12.5,
        fontWeight: FontWeight.w400,
        letterSpacing: 0,
      ),
      labelLarge: TextStyle(
        fontFamily: fontFamily,
        fontFamilyFallback: fallback,
        color: primaryText,
        fontSize: 14,
        fontWeight: FontWeight.w500,
        letterSpacing: 0,
      ),
      labelMedium: TextStyle(
        fontFamily: fontFamily,
        fontFamilyFallback: fallback,
        color: secondaryText,
        fontSize: 12,
        fontWeight: FontWeight.w500,
        letterSpacing: 0,
      ),
      labelSmall: TextStyle(
        fontFamily: fontFamily,
        fontFamilyFallback: fallback,
        color: secondaryText,
        fontSize: 11,
        fontWeight: FontWeight.w500,
        letterSpacing: 0,
      ),
    );
  }

  static ThemeData get lightTheme {
    final textTheme = _buildCondensedTextTheme(
      primaryText: textPrimary,
      secondaryText: textSecondary,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      fontFamily: fontFamily,
      fontFamilyFallback: fontFamilyFallback,
      scaffoldBackgroundColor: background,
      colorScheme: const ColorScheme(
        brightness: Brightness.light,
        primary: primaryStrong,
        onPrimary: Colors.white,
        secondary: primary,
        onSecondary: Colors.white,
        error: danger,
        onError: Colors.white,
        surface: surface,
        onSurface: textPrimary,
      ),
      textSelectionTheme: const TextSelectionThemeData(
        selectionColor: primarySoft,
        cursorColor: primaryStrong,
        selectionHandleColor: primary,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: surface,
        foregroundColor: textPrimary,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        scrolledUnderElevation: 1,
        systemOverlayStyle: SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.dark,
          statusBarBrightness: Brightness.light,
        ),
        titleTextStyle: TextStyle(
          fontFamily: fontFamily,
          fontFamilyFallback: fontFamilyFallback,
          color: textPrimary,
          fontSize: 18,
          fontWeight: FontWeight.w700,
          letterSpacing: 0,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primaryStrong,
          foregroundColor: Colors.white,
          minimumSize: const Size(64, 44),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radiusMd),
          ),
          textStyle: const TextStyle(
            fontFamily: fontFamily,
            fontFamilyFallback: fontFamilyFallback,
            fontSize: 14.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 0,
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: primaryStrong,
          foregroundColor: Colors.white,
          minimumSize: const Size(64, 44),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radiusMd),
          ),
          textStyle: const TextStyle(
            fontFamily: fontFamily,
            fontFamilyFallback: fontFamilyFallback,
            fontSize: 14.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 0,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: primaryStrong,
          minimumSize: const Size(64, 44),
          side: const BorderSide(color: border),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radiusMd),
          ),
          textStyle: const TextStyle(
            fontFamily: fontFamily,
            fontFamilyFallback: fontFamilyFallback,
            fontSize: 14.5,
            fontWeight: FontWeight.w500,
            letterSpacing: 0,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: spaceLg,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMd),
          borderSide: const BorderSide(color: border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMd),
          borderSide: const BorderSide(color: border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMd),
          borderSide: const BorderSide(color: primary, width: 1.6),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMd),
          borderSide: const BorderSide(color: danger),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMd),
          borderSide: const BorderSide(color: danger, width: 1.6),
        ),
        labelStyle: const TextStyle(
          fontFamily: fontFamily,
          fontFamilyFallback: fontFamilyFallback,
          color: textSecondary,
          fontSize: 14,
          fontWeight: FontWeight.w500,
        ),
        hintStyle: TextStyle(
          fontFamily: fontFamily,
          fontFamilyFallback: fontFamilyFallback,
          color: textSecondary.withValues(alpha: 0.72),
          fontSize: 14,
          fontWeight: FontWeight.w400,
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: surfaceSky,
        selectedColor: primarySoft,
        side: BorderSide(color: primaryStrong.withValues(alpha: 0.28)),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusPill),
        ),
        labelStyle: const TextStyle(
          fontFamily: fontFamily,
          fontFamilyFallback: fontFamilyFallback,
          color: textPrimary,
          fontSize: 13,
          fontWeight: FontWeight.w500,
          letterSpacing: 0,
        ),
      ),
      cardTheme: CardThemeData(
        color: surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusLg),
          side: const BorderSide(color: border),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusLg),
          side: BorderSide(color: primaryStrong.withValues(alpha: 0.35)),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
      ),
      dividerTheme: const DividerThemeData(
        color: border,
        thickness: 1,
      ),
      textTheme: textTheme,
    );
  }

  static ThemeData get darkTheme {
    final textTheme = _buildCondensedTextTheme(
      primaryText: textPrimaryDark,
      secondaryText: textSecondaryDark,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      fontFamily: fontFamily,
      fontFamilyFallback: fontFamilyFallback,
      scaffoldBackgroundColor: backgroundDark,
      colorScheme: const ColorScheme(
        brightness: Brightness.dark,
        primary: primaryDarkTheme,
        onPrimary: backgroundDark,
        secondary: secondaryDarkTheme,
        onSecondary: Colors.white,
        error: errorDark,
        onError: backgroundDark,
        surface: surfaceDark,
        onSurface: textPrimaryDark,
      ),
      textSelectionTheme: const TextSelectionThemeData(
        selectionColor: surfaceVariantDark,
        cursorColor: rimHighlightDark,
        selectionHandleColor: primary,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: surfaceDark,
        foregroundColor: textPrimaryDark,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        scrolledUnderElevation: 1,
        systemOverlayStyle: SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.light,
          statusBarBrightness: Brightness.dark,
        ),
        titleTextStyle: TextStyle(
          fontFamily: fontFamily,
          fontFamilyFallback: fontFamilyFallback,
          color: textPrimaryDark,
          fontSize: 18,
          fontWeight: FontWeight.w700,
          letterSpacing: 0,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: secondary,
          foregroundColor: Colors.white,
          minimumSize: const Size(64, 44),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radiusMd),
          ),
          textStyle: const TextStyle(
            fontFamily: fontFamily,
            fontFamilyFallback: fontFamilyFallback,
            fontSize: 14.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 0,
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: secondary,
          foregroundColor: Colors.white,
          minimumSize: const Size(64, 44),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radiusMd),
          ),
          textStyle: const TextStyle(
            fontFamily: fontFamily,
            fontFamilyFallback: fontFamilyFallback,
            fontSize: 14.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 0,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: textPrimaryDark,
          minimumSize: const Size(64, 44),
          side: const BorderSide(color: borderDark),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radiusMd),
          ),
          textStyle: const TextStyle(
            fontFamily: fontFamily,
            fontFamilyFallback: fontFamilyFallback,
            fontSize: 14.5,
            fontWeight: FontWeight.w500,
            letterSpacing: 0,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surfaceDark,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: spaceLg,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMd),
          borderSide: const BorderSide(color: borderDark),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMd),
          borderSide: const BorderSide(color: borderDark),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMd),
          borderSide: const BorderSide(color: rimHighlightDark, width: 1.6),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMd),
          borderSide: const BorderSide(color: errorDark),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMd),
          borderSide: const BorderSide(color: errorDark, width: 1.6),
        ),
        labelStyle: const TextStyle(
          fontFamily: fontFamily,
          fontFamilyFallback: fontFamilyFallback,
          color: textSecondaryDark,
          fontSize: 14,
          fontWeight: FontWeight.w500,
        ),
        hintStyle: TextStyle(
          fontFamily: fontFamily,
          fontFamilyFallback: fontFamilyFallback,
          color: textSecondaryDark.withValues(alpha: 0.72),
          fontSize: 14,
          fontWeight: FontWeight.w400,
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: glassSurfaceDark,
        selectedColor: surfaceVariantDark,
        side: BorderSide(color: rimHighlightDark.withValues(alpha: 0.35)),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusPill),
        ),
        labelStyle: const TextStyle(
          fontFamily: fontFamily,
          fontFamilyFallback: fontFamilyFallback,
          color: textPrimaryDark,
          fontSize: 13,
          fontWeight: FontWeight.w500,
          letterSpacing: 0,
        ),
      ),
      cardTheme: CardThemeData(
        color: surfaceDark,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusLg),
          side: const BorderSide(color: borderDark),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: glassSurfaceDark,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusLg),
          side: BorderSide(color: rimHighlightDark.withValues(alpha: 0.42)),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: surfaceDark,
        surfaceTintColor: Colors.transparent,
      ),
      dividerTheme: const DividerThemeData(
        color: borderDark,
        thickness: 1,
      ),
      textTheme: textTheme,
    );
  }
}

extension ThemeContextExtension on BuildContext {
  ThemeData get theme => Theme.of(this);
  ColorScheme get colorScheme => Theme.of(this).colorScheme;
  bool get isDarkMode => Theme.of(this).brightness == Brightness.dark;

  Color get surfaceColor => colorScheme.surface;
  Color get backgroundColor => theme.scaffoldBackgroundColor;
  Color get textPrimaryColor => colorScheme.onSurface;
  Color get textSecondaryColor =>
      isDarkMode ? AppTheme.textSecondaryDark : AppTheme.textSecondary;
  Color get borderColor => isDarkMode ? AppTheme.borderDark : AppTheme.border;
  Color get strongBorderColor =>
      isDarkMode ? AppTheme.rimHighlightDark : AppTheme.primaryStrong;
  Color get cardColor => theme.cardTheme.color ?? colorScheme.surface;
  Color get primaryColor => colorScheme.primary;
  Color get secondaryColor => colorScheme.secondary;

  /// Permukaan baca/form/kuis/tabel solid yang menjaga keterbacaan maksimal.
  Color get solidContentColor =>
      isDarkMode ? AppTheme.surfaceDark : AppTheme.surface;

  /// Permukaan sekunder/tinted lembut (`#E0F2FE` di Light Mode, `#0C3B5E` di Dark Mode).
  Color get tintedSurfaceColor =>
      isDarkMode ? AppTheme.glassSurfaceDark : AppTheme.surfaceSky;

  // Adaptive accent colors with guaranteed WCAG AA contrast on both light & dark surfaces
  Color get primaryAccent =>
      isDarkMode ? AppTheme.primaryDarkTheme : AppTheme.primaryStrong;
  Color get secondaryAccent =>
      isDarkMode ? AppTheme.rimHighlightDark : AppTheme.secondary;
  Color get successAccent =>
      isDarkMode ? AppTheme.successDark : AppTheme.success;
  Color get warningAccent =>
      isDarkMode ? AppTheme.warningDark : AppTheme.warning;
  Color get errorAccent => isDarkMode ? AppTheme.errorDark : AppTheme.danger;
}
