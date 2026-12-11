import 'package:flutter/material.dart';

/// Custom semantic color tokens aligned with POS v4 Minimarket Design System.
@immutable
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.canvas,
    required this.surface,
    required this.subtle,
    required this.borderDefault,
    required this.borderDashed,
    required this.textPrimary,
    required this.textSecondary,
    required this.accentPrimary,
    required this.onAccent,
    required this.accentTint,
    required this.accentTintText,
    required this.registerBlue,
    required this.registerChip,
    required this.registerSubtext,
    required this.actionGreen,
    required this.onActionGreen,
    required this.actionGreenSoft,
    required this.actionGreenFlash,
    required this.actionGreenText,
    required this.danger,
    required this.onDanger,
    required this.warning,
    required this.warningTint,
  });

  final Color canvas;
  final Color surface;
  final Color subtle;
  final Color borderDefault;
  final Color borderDashed;
  final Color textPrimary;
  final Color textSecondary;
  final Color accentPrimary;
  final Color onAccent;
  final Color accentTint;
  final Color accentTintText;
  final Color registerBlue;
  final Color registerChip;
  final Color registerSubtext;
  final Color actionGreen;
  final Color onActionGreen;
  final Color actionGreenSoft;
  final Color actionGreenFlash;
  final Color actionGreenText;
  final Color danger;
  final Color onDanger;
  final Color warning;
  final Color warningTint;

  static const AppColors light = AppColors(
    canvas: Color(0xFFF4F6FA),
    surface: Color(0xFFFFFFFF),
    subtle: Color(0xFFF1F5F9),
    borderDefault: Color(0xFFE2E8F0),
    borderDashed: Color(0xFFCBD5E1),
    textPrimary: Color(0xFF111827),
    textSecondary: Color(0xFF5B6577),
    accentPrimary: Color(0xFF0068D6),
    onAccent: Color(0xFFFFFFFF),
    accentTint: Color(0xFFEBF4FF),
    accentTintText: Color(0xFF0052AD),
    registerBlue: Color(0xFF0059C1),
    registerChip: Color(0xFF0A469B),
    registerSubtext: Color(0xFFDBEAFE),
    actionGreen: Color(0xFF16A34A),
    onActionGreen: Color(0xFFFFFFFF),
    actionGreenSoft: Color(0xFFE8F7EE),
    actionGreenFlash: Color(0xFFF0FDF4),
    actionGreenText: Color(0xFF15803D),
    danger: Color(0xFFDC2626),
    onDanger: Color(0xFFFFFFFF),
    warning: Color(0xFF9A5400),
    warningTint: Color(0xFFFEF4E0),
  );

  static const AppColors dark = AppColors(
    canvas: Color(0xFF0D1117),
    surface: Color(0xFF161B22),
    subtle: Color(0xFF1F2937),
    borderDefault: Color(0xFF2D3748),
    borderDashed: Color(0xFF374151),
    textPrimary: Color(0xFFF3F6FA),
    textSecondary: Color(0xFF9CA3AF),
    accentPrimary: Color(0xFF58A6FF),
    onAccent: Color(0xFF07172B),
    accentTint: Color(0xFF17253B),
    accentTintText: Color(0xFF93C5FD),
    registerBlue: Color(0xFF0B428A),
    registerChip: Color(0xFF083269),
    registerSubtext: Color(0xFFBFDBFE),
    actionGreen: Color(0xFF22C55E),
    onActionGreen: Color(0xFF052E16),
    actionGreenSoft: Color(0xFF0F2E1D),
    actionGreenFlash: Color(0xFF0E291B),
    actionGreenText: Color(0xFF4ADE80),
    danger: Color(0xFFF87171),
    onDanger: Color(0xFF07172B),
    warning: Color(0xFFFBBF24),
    warningTint: Color(0xFF2D210B),
  );

  @override
  AppColors copyWith({
    Color? canvas,
    Color? surface,
    Color? subtle,
    Color? borderDefault,
    Color? borderDashed,
    Color? textPrimary,
    Color? textSecondary,
    Color? accentPrimary,
    Color? onAccent,
    Color? accentTint,
    Color? accentTintText,
    Color? registerBlue,
    Color? registerChip,
    Color? registerSubtext,
    Color? actionGreen,
    Color? onActionGreen,
    Color? actionGreenSoft,
    Color? actionGreenFlash,
    Color? actionGreenText,
    Color? danger,
    Color? onDanger,
    Color? warning,
    Color? warningTint,
  }) {
    return AppColors(
      canvas: canvas ?? this.canvas,
      surface: surface ?? this.surface,
      subtle: subtle ?? this.subtle,
      borderDefault: borderDefault ?? this.borderDefault,
      borderDashed: borderDashed ?? this.borderDashed,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      accentPrimary: accentPrimary ?? this.accentPrimary,
      onAccent: onAccent ?? this.onAccent,
      accentTint: accentTint ?? this.accentTint,
      accentTintText: accentTintText ?? this.accentTintText,
      registerBlue: registerBlue ?? this.registerBlue,
      registerChip: registerChip ?? this.registerChip,
      registerSubtext: registerSubtext ?? this.registerSubtext,
      actionGreen: actionGreen ?? this.actionGreen,
      onActionGreen: onActionGreen ?? this.onActionGreen,
      actionGreenSoft: actionGreenSoft ?? this.actionGreenSoft,
      actionGreenFlash: actionGreenFlash ?? this.actionGreenFlash,
      actionGreenText: actionGreenText ?? this.actionGreenText,
      danger: danger ?? this.danger,
      onDanger: onDanger ?? this.onDanger,
      warning: warning ?? this.warning,
      warningTint: warningTint ?? this.warningTint,
    );
  }

  @override
  AppColors lerp(ThemeExtension<AppColors>? other, double t) {
    if (other is! AppColors) return this;
    return AppColors(
      canvas: Color.lerp(canvas, other.canvas, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      subtle: Color.lerp(subtle, other.subtle, t)!,
      borderDefault: Color.lerp(borderDefault, other.borderDefault, t)!,
      borderDashed: Color.lerp(borderDashed, other.borderDashed, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      accentPrimary: Color.lerp(accentPrimary, other.accentPrimary, t)!,
      onAccent: Color.lerp(onAccent, other.onAccent, t)!,
      accentTint: Color.lerp(accentTint, other.accentTint, t)!,
      accentTintText: Color.lerp(accentTintText, other.accentTintText, t)!,
      registerBlue: Color.lerp(registerBlue, other.registerBlue, t)!,
      registerChip: Color.lerp(registerChip, other.registerChip, t)!,
      registerSubtext: Color.lerp(registerSubtext, other.registerSubtext, t)!,
      actionGreen: Color.lerp(actionGreen, other.actionGreen, t)!,
      onActionGreen: Color.lerp(onActionGreen, other.onActionGreen, t)!,
      actionGreenSoft: Color.lerp(actionGreenSoft, other.actionGreenSoft, t)!,
      actionGreenFlash: Color.lerp(
        actionGreenFlash,
        other.actionGreenFlash,
        t,
      )!,
      actionGreenText: Color.lerp(actionGreenText, other.actionGreenText, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      onDanger: Color.lerp(onDanger, other.onDanger, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      warningTint: Color.lerp(warningTint, other.warningTint, t)!,
    );
  }
}

/// Convenience accessor for [AppColors] from [BuildContext].
extension AppColorsContext on BuildContext {
  AppColors get appColors =>
      Theme.of(this).extension<AppColors>() ?? AppColors.light;
}

/// Six-step Plus Jakarta Sans typography helpers matching `DESIGN.md`.
abstract final class AppTextStyles {
  static const String fontFamily = 'PlusJakartaSans';

  static TextStyle displayTotal(Color color) => TextStyle(
    fontFamily: fontFamily,
    fontSize: 28,
    height: 34 / 28,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.02 * 28,
    fontFeatures: const [FontFeature.tabularFigures()],
    color: color,
  );

  static TextStyle titleScreen(Color color) => TextStyle(
    fontFamily: fontFamily,
    fontSize: 20,
    height: 26 / 20,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.01 * 20,
    color: color,
  );

  static TextStyle titleCard(Color color) => TextStyle(
    fontFamily: fontFamily,
    fontSize: 16,
    height: 22 / 16,
    fontWeight: FontWeight.w600,
    color: color,
  );

  static TextStyle bodyPrice(Color color) => TextStyle(
    fontFamily: fontFamily,
    fontSize: 15,
    height: 20 / 15,
    fontWeight: FontWeight.w700,
    fontFeatures: const [FontFeature.tabularFigures()],
    color: color,
  );

  static TextStyle bodyMain(
    Color color, {
    FontWeight weight = FontWeight.w500,
  }) => TextStyle(
    fontFamily: fontFamily,
    fontSize: 14,
    height: 20 / 14,
    fontWeight: weight,
    color: color,
  );

  static TextStyle captionMeta(
    Color color, {
    FontWeight weight = FontWeight.w500,
  }) => TextStyle(
    fontFamily: fontFamily,
    fontSize: 12,
    height: 16 / 12,
    fontWeight: weight,
    letterSpacing: 0.01 * 12,
    color: color,
  );
}

/// Radius constants aligned with `DESIGN.md`.
abstract final class AppRadii {
  static const double chip = 8;
  static const double control = 12;
  static const double card = 14;
  static const double navPill = 14;
  static const double dock = 16;
  static const double pill = 18;
  static const double circle = 999;
}

/// Application light and dark [ThemeData] factories.
abstract final class AppTheme {
  static ThemeData light() => _build(Brightness.light, AppColors.light);
  static ThemeData dark() => _build(Brightness.dark, AppColors.dark);

  static ThemeData _build(Brightness brightness, AppColors colors) {
    final baseScheme = ColorScheme(
      brightness: brightness,
      primary: colors.accentPrimary,
      onPrimary: colors.onAccent,
      primaryContainer: colors.accentTint,
      onPrimaryContainer: colors.accentTintText,
      secondary: colors.accentPrimary,
      onSecondary: colors.onAccent,
      secondaryContainer: colors.subtle,
      onSecondaryContainer: colors.textPrimary,
      error: colors.danger,
      onError: colors.onDanger,
      surface: colors.surface,
      onSurface: colors.textPrimary,
      onSurfaceVariant: colors.textSecondary,
      outline: colors.borderDefault,
      outlineVariant: colors.borderDashed,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      fontFamily: AppTextStyles.fontFamily,
      colorScheme: baseScheme,
      scaffoldBackgroundColor: colors.canvas,
      extensions: [colors],
      dividerColor: colors.borderDefault,
      appBarTheme: AppBarTheme(
        backgroundColor: colors.canvas,
        foregroundColor: colors.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      cardTheme: CardThemeData(
        color: colors.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.card),
          side: BorderSide(color: colors.borderDefault),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colors.canvas,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 14,
        ),
        hintStyle: AppTextStyles.bodyMain(
          colors.textSecondary,
          weight: FontWeight.w400,
        ),
        labelStyle: AppTextStyles.bodyMain(colors.textSecondary),
        errorStyle: AppTextStyles.captionMeta(colors.danger),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.control),
          borderSide: BorderSide(color: colors.borderDefault),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.control),
          borderSide: BorderSide(color: colors.accentPrimary, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.control),
          borderSide: BorderSide(color: colors.danger),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.control),
          borderSide: BorderSide(color: colors.danger, width: 1.5),
        ),
        disabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.control),
          borderSide: BorderSide(color: colors.borderDefault),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: colors.accentPrimary,
          foregroundColor: colors.onAccent,
          disabledBackgroundColor: colors.subtle,
          disabledForegroundColor: colors.textSecondary,
          minimumSize: const Size(0, 52),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadii.control),
          ),
          textStyle: AppTextStyles.bodyMain(
            colors.onAccent,
            weight: FontWeight.w700,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          backgroundColor: colors.surface,
          foregroundColor: colors.accentPrimary,
          side: BorderSide(color: colors.borderDefault),
          minimumSize: const Size(0, 48),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadii.control),
          ),
          textStyle: AppTextStyles.bodyMain(
            colors.accentPrimary,
            weight: FontWeight.w600,
          ),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: const Color(0xFF111827),
        contentTextStyle: AppTextStyles.bodyMain(Colors.white),
        actionTextColor: const Color(0xFF6CB4FF),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.control),
        ),
      ),
    );
  }
}
