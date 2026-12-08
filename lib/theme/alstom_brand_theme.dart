import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// ============================================================================
/// ALSTOM PTW Online — Single Consolidated Brand & UI Theme File
/// ============================================================================
/// Every design value in this file is marked either:
///   - OFFICIAL — directly extracted from alstom.com (:root CSS / SVG sprite)
///                or official PTW forms (CL1-PMG-FRM-* Rev A / index.html LOGO).
///   - ASSUMED  — chosen for Flutter app usability, outdoor contrast, dark mode,
///                or open-source font substitution.
///
/// NOTE: Printed A4 PDF forms (`lib/pdf/`) DO NOT use this theme; they keep
/// their frozen official paper-form styling (`official_form_styles.dart`).
/// ============================================================================

/// Logo & visual brand asset paths.
abstract final class AlstomBrandAssets {
  /// OFFICIAL — Extracted verbatim from `01_App/index.html` (`const LOGO.alstom`)
  /// matching official ALSTOM paper form headers.
  static const String alstomLogo = 'assets/logos/alstom.png';

  /// OFFICIAL — Extracted verbatim from `01_App/index.html` (`const LOGO.rowad`)
  /// for CATLDP-LOT 1, CATLDP-LOT 3, and B10 partner headers.
  static const String rowadLogo = 'assets/logos/rowad.png';

  /// OFFICIAL — Extracted verbatim from `01_App/index.html` (`const LOGO.cp`)
  /// for CATLDP-LOT 2 and B10 partner headers.
  static const String cpLogo = 'assets/logos/cp.png';
}

/// All brand, surface, semantic, and permit-type colors.
abstract final class AlstomColors {
  // ---------------------------------------------------------------------------
  // Primary Brand & Core Surfaces
  // ---------------------------------------------------------------------------
  /// OFFICIAL — Source: alstom.com `:root --color-primary-brand` (#142846).
  /// Deep Navy used for primary buttons, featured cards, tooltips, and badges.
  static const Color primaryNavy = Color(0xFF142846);

  /// OFFICIAL — Source: alstom.com `:root --color-primary-text` (#1E3246).
  /// Dark Slate Navy used for headings, body text, and wordmark letters.
  static const Color primaryInk = Color(0xFF1E3246);

  /// OFFICIAL — Source: alstom.com `:root --color-primary-grey` (#E6E6F0).
  /// Cool Lavender-Grey used as the main app scaffold canvas.
  static const Color canvasGrey = Color(0xFFE6E6F0);

  /// OFFICIAL — Source: alstom.com `:root --color-secondary-red` (#DC3223).
  /// Alstom Signal Red used for the logo spiral 'O', hover accents, and active indicators.
  static const Color signalRed = Color(0xFFDC3223);

  /// OFFICIAL — Source: alstom.com `:root --color-secondary-red-a11y` (#C72618).
  /// Accessible red (5.6:1 on white) for small red text, errors, and critical CTAs.
  static const Color accessibleRed = Color(0xFFC72618);

  // ---------------------------------------------------------------------------
  // Extended Brand Accents
  // ---------------------------------------------------------------------------
  /// OFFICIAL — Source: alstom.com `:root --color-secondary-blue` (#2B4CEE).
  static const Color electricBlue = Color(0xFF2B4CEE);

  /// OFFICIAL — Source: alstom.com `:root --color-secondary-purple` (#9647DE).
  static const Color brandPurple = Color(0xFF9647DE);

  /// OFFICIAL — Source: alstom.com `:root --color-secondary-green` (#76C771).
  static const Color ecoGreen = Color(0xFF76C771);

  /// OFFICIAL — Source: alstom.com `.c-green` (#048158).
  static const Color ecoGreenDark = Color(0xFF048158);

  // ---------------------------------------------------------------------------
  // Neutrals
  // ---------------------------------------------------------------------------
  /// OFFICIAL — Source: alstom.com `:root --color-white` (#FFFFFF).
  static const Color white = Color(0xFFFFFFFF);

  /// OFFICIAL — Source: alstom.com `:root --color-neutral-extralight` (#F3F5FD).
  static const Color surfaceSubtle = Color(0xFFF3F5FD);

  /// OFFICIAL — Source: alstom.com `:root --color-neutral-light` (#DEDEDE).
  static const Color borderLight = Color(0xFFDEDEDE);

  /// OFFICIAL — Source: alstom.com `:root --color-neutral-medium` (#929292).
  static const Color borderMedium = Color(0xFF929292);

  /// OFFICIAL — Source: alstom.com `:root --color-neutral-strong` (#262626).
  static const Color neutralStrong = Color(0xFF262626);

  /// OFFICIAL — Source: alstom.com `:root --color-black` (#000000).
  static const Color black = Color(0xFF000000);

  /// ASSUMED — Secondary text slate chosen for WCAG AA readability outdoors
  /// on #FFFFFF and #E6E6F0 (alstom.com uses #929292 for borders, too faint for small copy).
  static const Color textSecondary = Color(0xFF516173);

  // ---------------------------------------------------------------------------
  // Semantic / Status Colors
  // ---------------------------------------------------------------------------
  /// OFFICIAL — Source: alstom.com `:root --color-success-light` (#DBFAE6).
  static const Color successLight = Color(0xFFDBFAE6);

  /// OFFICIAL — Source: alstom.com `:root --color-success` (#17B26A).
  static const Color success = Color(0xFF17B26A);

  /// OFFICIAL — Source: alstom.com `:root --color-success-dark` (#085D3A).
  static const Color successDark = Color(0xFF085D3A);

  /// OFFICIAL — Source: alstom.com `:root --color-alert-light` (#FEEFC7).
  static const Color alertLight = Color(0xFFFEEFC7);

  /// OFFICIAL — Source: alstom.com `:root --color-alert` (#F79009).
  static const Color alert = Color(0xFFF79009);

  /// OFFICIAL — Source: alstom.com `:root --color-alert-dark` (#93370D).
  static const Color alertDark = Color(0xFF93370D);

  /// OFFICIAL — Source: alstom.com `:root --color-error-light` (#FEE4E2).
  static const Color errorLight = Color(0xFFFEE4E2);

  /// OFFICIAL — Source: alstom.com `:root --color-error` (mapped to #C72618).
  static const Color error = Color(0xFFC72618);

  /// OFFICIAL — Source: alstom.com `:root --color-error-dark` (#912018).
  static const Color errorDark = Color(0xFF912018);

  /// ASSUMED — Info banner tint paired with official Electric Blue (#2B4CEE)
  /// and Deep Navy (#142846), as alstom.com has no `--color-info-*` variable.
  static const Color infoLight = Color(0xFFEEF2FF);
  static const Color info = electricBlue;
  static const Color infoDark = primaryNavy;

  // ---------------------------------------------------------------------------
  // Permit Type Badge Colors (Mapped to Brand Palette)
  // ---------------------------------------------------------------------------
  /// ASSUMED — TAP chip color mapped to official Accessible Red (#C72618)
  /// for high outdoor contrast with white chip text.
  static const Color tapBadge = accessibleRed;

  /// ASSUMED — GWP chip color mapped to official Electric Blue (#2B4CEE).
  static const Color gwpBadge = electricBlue;

  /// ASSUMED — SWAP chip color mapped to official Brand Purple (#9647DE).
  static const Color swapBadge = brandPurple;

  /// ASSUMED — ENR Notice chip color (#B25F00) carried from prototype
  /// for >= 4.5:1 white-text contrast outdoors (official #F79009 is too bright for white text).
  static const Color enrBadge = Color(0xFFB25F00);

  // ---------------------------------------------------------------------------
  // Signature Pad Ink
  // ---------------------------------------------------------------------------
  /// ASSUMED — Blue ballpoint pen ink (#0B2A8A) carried from prototype `sigPad()`.
  static const Color signatureInk = Color(0xFF0B2A8A);

  // ---------------------------------------------------------------------------
  // Dark Mode Palette (Optional Theme Extension)
  // ---------------------------------------------------------------------------
  /// ASSUMED — alstom.com is light-only; these values extend #142846/#1E3246
  /// for optional dark-mode use in low-light/night rail operations.
  static const Color darkCanvas = Color(0xFF0C1829);
  static const Color darkSurface = Color(0xFF142846);
  static const Color darkSurfaceSubtle = Color(0xFF1B3152);
  static const Color darkTextPrimary = Color(0xFFF3F5FD);
  static const Color darkTextSecondary = Color(0xFFB6C4D6);
  static const Color darkTextMuted = Color(0xFF8295AE);
  static const Color darkRedAccent = Color(0xFFF05A4B);
}

/// Spacing scale matching alstom.com `:root --space-*` (`1rem = 16px`).
abstract final class AlstomSpacing {
  /// OFFICIAL — `--space-neg-2` (0.25rem)
  static const double xs = 4.0;

  /// OFFICIAL — `--space-neg-1` (0.5rem)
  static const double sm = 8.0;

  /// OFFICIAL — `--space-1` (0.75rem)
  static const double md = 12.0;

  /// OFFICIAL — `--space-2` (0.875rem)
  static const double mdPlus = 14.0;

  /// OFFICIAL — `--space-3` (1.125rem)
  static const double lg = 18.0;

  /// OFFICIAL — `--space-4` (1.375rem)
  static const double xl = 22.0;

  /// OFFICIAL — `--space-5` (1.75rem)
  static const double xxl = 28.0;

  /// OFFICIAL — `--space-6` (2rem)
  static const double xxxl = 32.0;

  /// OFFICIAL — `--space-7` (2.75rem)
  static const double huge = 44.0;

  /// OFFICIAL — `--space-8` (3.5rem)
  static const double section = 56.0;
}

/// Outdoor site usability touch-target minimum.
abstract final class AlstomTouchTargets {
  /// ASSUMED — Minimum 48dp touch target for gloved/outdoor mobile site use
  /// (prototype used 44px on web; Material & Android outdoor guideline = 48dp).
  static const double minTarget = 48.0;
}

/// Border radii matching alstom.com components.
abstract final class AlstomRadii {
  /// OFFICIAL — alstom.com tooltips / small menus (0.25rem).
  static const double xs = 4.0;

  /// OFFICIAL — alstom.com `.teaser-card` border-radius (0.75rem).
  static const double card = 12.0;

  /// OFFICIAL — alstom.com `.form__input` & `.teaser-solution` (1.375rem).
  static const double input = 22.0;

  /// OFFICIAL — alstom.com pill tags & stadium buttons.
  static const double pill = 999.0;

  /// OFFICIAL — alstom.com `.button` asymmetric directional CTA (`0 30px 30px 0`).
  static const BorderRadiusDirectional asymmetricCta =
      BorderRadiusDirectional.only(
    topEnd: Radius.circular(30.0),
    bottomEnd: Radius.circular(30.0),
  );
}

/// Motion timings matching alstom.com `--transition-duration-*`.
abstract final class AlstomMotion {
  /// OFFICIAL — `--transition-duration-short` (0.1s)
  static const Duration short = Duration(milliseconds: 100);

  /// OFFICIAL — `--transition-duration` (0.3s)
  static const Duration base = Duration(milliseconds: 300);

  /// OFFICIAL — `--transition-duration-long` (0.5s)
  static const Duration long = Duration(milliseconds: 500);

  /// OFFICIAL — `--transition-easing` (`ease-in-out`)
  static const Curve curve = Curves.easeInOut;
}

/// Flat-surface-first elevation shadows matching alstom.com.
abstract final class AlstomShadows {
  /// OFFICIAL — alstom.com `.box__share`
  static const List<BoxShadow> subtle = [
    BoxShadow(
      color: Color.fromRGBO(0, 0, 0, 0.05),
      offset: Offset(0, 3),
      blurRadius: 6,
    ),
  ];

  /// OFFICIAL — alstom.com `.tippy-tooltip`
  static const List<BoxShadow> tooltip = [
    BoxShadow(
      color: Color.fromRGBO(0, 0, 0, 0.20),
      offset: Offset(0, 2),
      blurRadius: 20,
    ),
  ];

  /// OFFICIAL — alstom.com `.panel-country`
  static const List<BoxShadow> dropdown = [
    BoxShadow(
      color: Color.fromRGBO(0, 0, 0, 0.30),
      offset: Offset(0, 18),
      blurRadius: 22,
    ),
  ];

  /// OFFICIAL — alstom.com `.highlighted-bloc`
  static const List<BoxShadow> highlight = [
    BoxShadow(
      color: Color.fromRGBO(30, 50, 70, 0.40),
      offset: Offset(0, 2),
      blurRadius: 44,
    ),
  ];
}

/// ThemeExtension exposing Alstom's semantic canvas, status, and permit colors.
@immutable
class AlstomSemanticColors extends ThemeExtension<AlstomSemanticColors> {
  const AlstomSemanticColors({
    required this.canvas,
    required this.surfaceSubtle,
    required this.signalRed,
    required this.successLight,
    required this.success,
    required this.successDark,
    required this.alertLight,
    required this.alert,
    required this.alertDark,
    required this.errorLight,
    required this.error,
    required this.errorDark,
    required this.infoLight,
    required this.info,
    required this.infoDark,
    required this.tapBadge,
    required this.gwpBadge,
    required this.swapBadge,
    required this.enrBadge,
  });

  final Color canvas;
  final Color surfaceSubtle;
  final Color signalRed;

  final Color successLight;
  final Color success;
  final Color successDark;

  final Color alertLight;
  final Color alert;
  final Color alertDark;

  final Color errorLight;
  final Color error;
  final Color errorDark;

  final Color infoLight;
  final Color info;
  final Color infoDark;

  final Color tapBadge;
  final Color gwpBadge;
  final Color swapBadge;
  final Color enrBadge;

  static const AlstomSemanticColors light = AlstomSemanticColors(
    canvas: AlstomColors.canvasGrey,
    surfaceSubtle: AlstomColors.surfaceSubtle,
    signalRed: AlstomColors.signalRed,
    successLight: AlstomColors.successLight,
    success: AlstomColors.success,
    successDark: AlstomColors.successDark,
    alertLight: AlstomColors.alertLight,
    alert: AlstomColors.alert,
    alertDark: AlstomColors.alertDark,
    errorLight: AlstomColors.errorLight,
    error: AlstomColors.error,
    errorDark: AlstomColors.errorDark,
    infoLight: AlstomColors.infoLight,
    info: AlstomColors.info,
    infoDark: AlstomColors.infoDark,
    tapBadge: AlstomColors.tapBadge,
    gwpBadge: AlstomColors.gwpBadge,
    swapBadge: AlstomColors.swapBadge,
    enrBadge: AlstomColors.enrBadge,
  );

  static const AlstomSemanticColors dark = AlstomSemanticColors(
    canvas: AlstomColors.darkCanvas,
    surfaceSubtle: AlstomColors.darkSurfaceSubtle,
    signalRed: AlstomColors.darkRedAccent,
    successLight: Color(0xFF0E3524),
    success: AlstomColors.success,
    successDark: AlstomColors.successLight,
    alertLight: Color(0xFF3A270B),
    alert: AlstomColors.alert,
    alertDark: AlstomColors.alertLight,
    errorLight: Color(0xFF3F1616),
    error: AlstomColors.darkRedAccent,
    errorDark: AlstomColors.errorLight,
    infoLight: Color(0xFF17284E),
    info: Color(0xFF6B86FF),
    infoDark: AlstomColors.darkTextPrimary,
    tapBadge: AlstomColors.darkRedAccent,
    gwpBadge: Color(0xFF6EA4FF),
    swapBadge: Color(0xFFB48CF0),
    enrBadge: Color(0xFFF0A54A),
  );

  @override
  AlstomSemanticColors copyWith({
    Color? canvas,
    Color? surfaceSubtle,
    Color? signalRed,
    Color? successLight,
    Color? success,
    Color? successDark,
    Color? alertLight,
    Color? alert,
    Color? alertDark,
    Color? errorLight,
    Color? error,
    Color? errorDark,
    Color? infoLight,
    Color? info,
    Color? infoDark,
    Color? tapBadge,
    Color? gwpBadge,
    Color? swapBadge,
    Color? enrBadge,
  }) {
    return AlstomSemanticColors(
      canvas: canvas ?? this.canvas,
      surfaceSubtle: surfaceSubtle ?? this.surfaceSubtle,
      signalRed: signalRed ?? this.signalRed,
      successLight: successLight ?? this.successLight,
      success: success ?? this.success,
      successDark: successDark ?? this.successDark,
      alertLight: alertLight ?? this.alertLight,
      alert: alert ?? this.alert,
      alertDark: alertDark ?? this.alertDark,
      errorLight: errorLight ?? this.errorLight,
      error: error ?? this.error,
      errorDark: errorDark ?? this.errorDark,
      infoLight: infoLight ?? this.infoLight,
      info: info ?? this.info,
      infoDark: infoDark ?? this.infoDark,
      tapBadge: tapBadge ?? this.tapBadge,
      gwpBadge: gwpBadge ?? this.gwpBadge,
      swapBadge: swapBadge ?? this.swapBadge,
      enrBadge: enrBadge ?? this.enrBadge,
    );
  }

  @override
  AlstomSemanticColors lerp(
    covariant ThemeExtension<AlstomSemanticColors>? other,
    double t,
  ) {
    if (other is! AlstomSemanticColors) return this;
    return AlstomSemanticColors(
      canvas: Color.lerp(canvas, other.canvas, t) ?? canvas,
      surfaceSubtle:
          Color.lerp(surfaceSubtle, other.surfaceSubtle, t) ?? surfaceSubtle,
      signalRed: Color.lerp(signalRed, other.signalRed, t) ?? signalRed,
      successLight:
          Color.lerp(successLight, other.successLight, t) ?? successLight,
      success: Color.lerp(success, other.success, t) ?? success,
      successDark:
          Color.lerp(successDark, other.successDark, t) ?? successDark,
      alertLight: Color.lerp(alertLight, other.alertLight, t) ?? alertLight,
      alert: Color.lerp(alert, other.alert, t) ?? alert,
      alertDark: Color.lerp(alertDark, other.alertDark, t) ?? alertDark,
      errorLight: Color.lerp(errorLight, other.errorLight, t) ?? errorLight,
      error: Color.lerp(error, other.error, t) ?? error,
      errorDark: Color.lerp(errorDark, other.errorDark, t) ?? errorDark,
      infoLight: Color.lerp(infoLight, other.infoLight, t) ?? infoLight,
      info: Color.lerp(info, other.info, t) ?? info,
      infoDark: Color.lerp(infoDark, other.infoDark, t) ?? infoDark,
      tapBadge: Color.lerp(tapBadge, other.tapBadge, t) ?? tapBadge,
      gwpBadge: Color.lerp(gwpBadge, other.gwpBadge, t) ?? gwpBadge,
      swapBadge: Color.lerp(swapBadge, other.swapBadge, t) ?? swapBadge,
      enrBadge: Color.lerp(enrBadge, other.enrBadge, t) ?? enrBadge,
    );
  }
}

extension AlstomThemeContext on BuildContext {
  AlstomSemanticColors get alstomColors =>
      Theme.of(this).extension<AlstomSemanticColors>() ??
      AlstomSemanticColors.light;
}

/// Consolidated Material 3 Theme builder for ALSTOM PTW Online.
abstract final class AlstomBrandTheme {
  /// Default corporate light theme matching alstom.com.
  static ThemeData light() {
    const colorScheme = ColorScheme(
      brightness: Brightness.light,
      primary: AlstomColors.primaryNavy,
      onPrimary: AlstomColors.white,
      primaryContainer: AlstomColors.surfaceSubtle,
      onPrimaryContainer: AlstomColors.primaryInk,
      secondary: AlstomColors.signalRed,
      onSecondary: AlstomColors.white,
      secondaryContainer: AlstomColors.errorLight,
      onSecondaryContainer: AlstomColors.errorDark,
      tertiary: AlstomColors.electricBlue,
      onTertiary: AlstomColors.white,
      tertiaryContainer: AlstomColors.infoLight,
      onTertiaryContainer: AlstomColors.infoDark,
      error: AlstomColors.accessibleRed,
      onError: AlstomColors.white,
      errorContainer: AlstomColors.errorLight,
      onErrorContainer: AlstomColors.errorDark,
      surface: AlstomColors.white,
      onSurface: AlstomColors.primaryInk,
      onSurfaceVariant: AlstomColors.textSecondary,
      surfaceContainerLowest: AlstomColors.white,
      surfaceContainerLow: AlstomColors.surfaceSubtle,
      surfaceContainer: AlstomColors.canvasGrey,
      surfaceContainerHigh: Color(0xFFDADAE8),
      surfaceContainerHighest: Color(0xFFD0D0E0),
      outline: AlstomColors.borderMedium,
      outlineVariant: AlstomColors.borderLight,
      shadow: AlstomColors.black,
      scrim: Color.fromRGBO(20, 40, 70, 0.72),
      inverseSurface: AlstomColors.primaryNavy,
      onInverseSurface: AlstomColors.white,
      inversePrimary: AlstomColors.electricBlue,
    );

    return _buildThemeData(
      colorScheme: colorScheme,
      semanticColors: AlstomSemanticColors.light,
      scaffoldBackground: AlstomColors.canvasGrey,
      textTheme: _buildTextTheme(
        baseColor: AlstomColors.primaryInk,
        mutedColor: AlstomColors.textSecondary,
      ),
      isDark: false,
    );
  }

  /// ASSUMED — Optional dark mode for night track work or low-light control rooms.
  static ThemeData dark() {
    const colorScheme = ColorScheme(
      brightness: Brightness.dark,
      primary: AlstomColors.electricBlue,
      onPrimary: AlstomColors.white,
      primaryContainer: AlstomColors.darkSurfaceSubtle,
      onPrimaryContainer: AlstomColors.darkTextPrimary,
      secondary: AlstomColors.darkRedAccent,
      onSecondary: AlstomColors.white,
      secondaryContainer: Color(0xFF4B1A1A),
      onSecondaryContainer: AlstomColors.errorLight,
      tertiary: AlstomColors.ecoGreen,
      onTertiary: AlstomColors.primaryNavy,
      tertiaryContainer: Color(0xFF103A27),
      onTertiaryContainer: AlstomColors.successLight,
      error: AlstomColors.darkRedAccent,
      onError: AlstomColors.white,
      errorContainer: Color(0xFF4A1818),
      onErrorContainer: AlstomColors.errorLight,
      surface: AlstomColors.darkSurface,
      onSurface: AlstomColors.darkTextPrimary,
      onSurfaceVariant: AlstomColors.darkTextSecondary,
      surfaceContainerLowest: AlstomColors.darkCanvas,
      surfaceContainerLow: AlstomColors.darkSurface,
      surfaceContainer: AlstomColors.darkSurfaceSubtle,
      surfaceContainerHigh: Color(0xFF223C63),
      surfaceContainerHighest: Color(0xFF294673),
      outline: Color.fromRGBO(230, 230, 240, 0.28),
      outlineVariant: Color.fromRGBO(230, 230, 240, 0.14),
      shadow: AlstomColors.black,
      scrim: Color.fromRGBO(0, 0, 0, 0.72),
      inverseSurface: AlstomColors.white,
      onInverseSurface: AlstomColors.primaryInk,
      inversePrimary: AlstomColors.primaryNavy,
    );

    return _buildThemeData(
      colorScheme: colorScheme,
      semanticColors: AlstomSemanticColors.dark,
      scaffoldBackground: AlstomColors.darkCanvas,
      textTheme: _buildTextTheme(
        baseColor: AlstomColors.darkTextPrimary,
        mutedColor: AlstomColors.darkTextSecondary,
      ),
      isDark: true,
    );
  }

  static TextTheme _buildTextTheme({
    required Color baseColor,
    required Color mutedColor,
  }) {
    /// ASSUMED — `Plus Jakarta Sans` substitutes for Alstom's proprietary
    /// `Antartica` display typeface (alstom.com uses `Antartica` 300/400/600).
    TextStyle displayStyle(double size, double height, double tracking) =>
        GoogleFonts.plusJakartaSans(
          fontSize: size,
          fontWeight: FontWeight.w500,
          height: height,
          letterSpacing: tracking,
          color: baseColor,
        );

    /// OFFICIAL — Source: alstom.com `--font-family-body: "Noto Sans", Arial, sans-serif`.
    TextStyle bodyStyle(
      double size,
      FontWeight weight,
      double height, {
      double tracking = -0.1,
      Color? color,
    }) =>
        GoogleFonts.notoSans(
          fontSize: size,
          fontWeight: weight,
          height: height,
          letterSpacing: tracking,
          color: color ?? baseColor,
        );

    return TextTheme(
      displayLarge: displayStyle(44, 1.14, -1.0),
      displayMedium: displayStyle(36, 1.16, -0.8),
      displaySmall: displayStyle(30, 1.18, -0.5),
      headlineLarge: displayStyle(26, 1.20, -0.4),
      headlineMedium: displayStyle(22, 1.24, -0.3),
      headlineSmall: displayStyle(19, 1.28, -0.2),
      titleLarge: bodyStyle(18, FontWeight.w700, 1.30, tracking: -0.2),
      titleMedium: bodyStyle(16, FontWeight.w600, 1.35, tracking: -0.15),
      titleSmall: bodyStyle(14, FontWeight.w700, 1.35, tracking: -0.1),
      bodyLarge: bodyStyle(16, FontWeight.w400, 1.45),
      bodyMedium: bodyStyle(14, FontWeight.w400, 1.45),
      bodySmall: bodyStyle(12, FontWeight.w400, 1.35, tracking: 0, color: mutedColor),
      labelLarge: bodyStyle(14, FontWeight.w600, 1.20),
      labelMedium: bodyStyle(12, FontWeight.w700, 1.20, tracking: 0),
      labelSmall: bodyStyle(11, FontWeight.w600, 1.20, tracking: 0, color: mutedColor),
    );
  }

  static ThemeData _buildThemeData({
    required ColorScheme colorScheme,
    required AlstomSemanticColors semanticColors,
    required Color scaffoldBackground,
    required TextTheme textTheme,
    required bool isDark,
  }) {
    final borderDefault = isDark
        ? const Color.fromRGBO(230, 230, 240, 0.28)
        : AlstomColors.borderMedium;
    final focusColor =
        isDark ? AlstomColors.electricBlue : AlstomColors.primaryNavy;
    final errorColor =
        isDark ? AlstomColors.darkRedAccent : AlstomColors.accessibleRed;

    final baseInputBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(AlstomRadii.input),
      borderSide: BorderSide(color: borderDefault, width: 1.0),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: colorScheme.brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: scaffoldBackground,
      textTheme: textTheme,
      extensions: <ThemeExtension<dynamic>>[semanticColors],
      appBarTheme: AppBarTheme(
        backgroundColor: colorScheme.surface,
        foregroundColor: colorScheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        surfaceTintColor: Colors.transparent,
        shape: Border(
          bottom: BorderSide(
            color: isDark
                ? const Color.fromRGBO(230, 230, 240, 0.14)
                : AlstomColors.surfaceSubtle,
            width: 1,
          ),
        ),
      ),
      cardTheme: CardThemeData(
        color: colorScheme.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AlstomRadii.card),
          side: BorderSide(color: colorScheme.outlineVariant, width: 1),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor:
              isDark ? AlstomColors.electricBlue : AlstomColors.primaryNavy,
          foregroundColor: AlstomColors.white,
          elevation: 0,
          minimumSize: const Size(0, AlstomTouchTargets.minTarget),
          padding: const EdgeInsets.symmetric(
            horizontal: AlstomSpacing.xl,
            vertical: AlstomSpacing.md,
          ),
          shape: const StadiumBorder(),
          textStyle: textTheme.labelLarge,
        ).copyWith(
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.disabled)) {
              return isDark
                  ? const Color.fromRGBO(230, 230, 240, 0.14)
                  : AlstomColors.borderLight;
            }
            if (states.contains(WidgetState.hovered) ||
                states.contains(WidgetState.pressed)) {
              return AlstomColors.signalRed;
            }
            return isDark ? AlstomColors.electricBlue : AlstomColors.primaryNavy;
          }),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: colorScheme.onSurface,
          backgroundColor: colorScheme.surface,
          minimumSize: const Size(0, AlstomTouchTargets.minTarget),
          padding: const EdgeInsets.symmetric(
            horizontal: AlstomSpacing.xl,
            vertical: AlstomSpacing.md,
          ),
          side: BorderSide(color: colorScheme.onSurface, width: 1.5),
          shape: const StadiumBorder(),
          textStyle: textTheme.labelLarge,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: colorScheme.onSurface,
          minimumSize: const Size(0, AlstomTouchTargets.minTarget),
          textStyle: textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700),
          shape: const StadiumBorder(),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colorScheme.surface,
        constraints: const BoxConstraints(
          minHeight: AlstomTouchTargets.minTarget,
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AlstomSpacing.lg,
          vertical: AlstomSpacing.mdPlus,
        ),
        hintStyle: textTheme.bodyMedium?.copyWith(
          color: isDark ? AlstomColors.darkTextMuted : AlstomColors.borderMedium,
        ),
        border: baseInputBorder,
        enabledBorder: baseInputBorder,
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AlstomRadii.input),
          borderSide: BorderSide(color: focusColor, width: 1.8),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AlstomRadii.input),
          borderSide: BorderSide(color: errorColor, width: 1.4),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AlstomRadii.input),
          borderSide: BorderSide(color: errorColor, width: 1.8),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: colorScheme.surface,
        selectedColor: AlstomColors.primaryNavy,
        labelStyle: textTheme.labelMedium,
        side: BorderSide(color: colorScheme.outlineVariant),
        shape: const StadiumBorder(),
        padding: const EdgeInsets.symmetric(
          horizontal: AlstomSpacing.md,
          vertical: AlstomSpacing.xs,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: colorScheme.surface,
        surfaceTintColor: Colors.transparent,
        height: 70,
        indicatorColor: isDark
            ? const Color.fromRGBO(220, 50, 35, 0.22)
            : const Color.fromRGBO(20, 40, 70, 0.10),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: selected
                ? (isDark ? AlstomColors.darkRedAccent : AlstomColors.signalRed)
                : colorScheme.onSurfaceVariant,
          );
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return textTheme.labelMedium?.copyWith(
            color: selected
                ? colorScheme.onSurface
                : colorScheme.onSurfaceVariant,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
          );
        }),
      ),
      dividerTheme: DividerThemeData(
        color: colorScheme.outlineVariant,
        thickness: 1,
        space: 1,
      ),
    );
  }
}
