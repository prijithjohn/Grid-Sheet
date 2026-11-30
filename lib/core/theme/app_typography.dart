import 'package:flutter/material.dart';

import 'app_colors.dart';

/// Design system typography hierarchy for Grid Sheet desktop UI.
class AppTypography {
  AppTypography._();

  static const String uiFontFamily = 'Inter';
  static const String monoFontFamily = 'JetBrains Mono';

  static const List<String> uiFontFallbacks = [
    'Segoe UI',
    '-apple-system',
    'BlinkMacSystemFont',
    'Arial',
    'sans-serif',
  ];

  static const List<String> monoFontFallbacks = [
    'Consolas',
    'Cascadia Mono',
    'Courier New',
    'monospace',
  ];

  static const List<String> serifFontFallbacks = [
    'Georgia',
    'Times New Roman',
    'Cambria',
    'serif',
  ];

  /// Genuinely bundled and supported spreadsheet font families with 100% reliable rendering.
  static const List<String> supportedFontFamilies = [
    'JetBrains Mono',
    'Times New Roman',
    'Playfair Display',
    'Georgia',
    'Roboto',
    'Arial',
    'Courier New',
  ];

  /// Resolves any requested font family name (including legacy or imported Excel fonts)
  /// to an explicitly bundled, genuinely available font family.
  static String resolveFontFamily(String? requested) {
    if (requested == null || requested.trim().isEmpty) {
      return monoFontFamily;
    }
    final trimmed = requested.trim();
    if (supportedFontFamilies.contains(trimmed)) {
      return trimmed;
    }
    final lower = trimmed.toLowerCase();
    if (lower.contains('times') || lower.contains('cambria')) {
      return 'Times New Roman';
    }
    if (lower.contains('playfair') || lower.contains('merriweather')) {
      return 'Playfair Display';
    }
    if (lower.contains('georgia') ||
        lower.contains('garamond') ||
        lower.contains('serif')) {
      return 'Georgia';
    }
    if (lower.contains('roboto') ||
        lower.contains('segoe') ||
        lower.contains('lato') ||
        lower.contains('open sans')) {
      return 'Roboto';
    }
    if (lower.contains('arial') ||
        lower.contains('calibri') ||
        lower.contains('inter') ||
        lower.contains('verdana') ||
        lower.contains('sans')) {
      return 'Arial';
    }
    if (lower.contains('courier') ||
        lower.contains('consolas') ||
        lower.contains('mono')) {
      return 'Courier New';
    }
    return monoFontFamily;
  }

  static bool isSerifFamily(String family) {
    return family == 'Playfair Display' ||
        family == 'Merriweather' ||
        family == 'Georgia' ||
        family == 'Times New Roman';
  }

  static bool isMonoFamily(String family) {
    return family == 'JetBrains Mono' ||
        family == 'Roboto Mono' ||
        family == 'Courier New' ||
        family == 'Consolas';
  }

  static List<String> getFallbacksForFamily(String family) {
    if (isSerifFamily(family)) return serifFontFallbacks;
    if (isMonoFamily(family)) return monoFontFallbacks;
    return uiFontFallbacks;
  }

  // UI Chrome Styles (Inter)
  static const TextStyle titleBar = TextStyle(
    fontFamily: uiFontFamily,
    fontFamilyFallback: uiFontFallbacks,
    fontSize: 13,
    fontWeight: FontWeight.w700,
    color: AppColors.canvasWhite,
    letterSpacing: 0.2,
  );

  static const TextStyle titleBarDocument = TextStyle(
    fontFamily: uiFontFamily,
    fontFamilyFallback: uiFontFallbacks,
    fontSize: 12,
    fontWeight: FontWeight.w500,
    color: AppColors.canvasWhite,
  );

  static const TextStyle titleBarBadge = TextStyle(
    fontFamily: uiFontFamily,
    fontFamilyFallback: uiFontFallbacks,
    fontSize: 9,
    fontWeight: FontWeight.w700,
    letterSpacing: 0.3,
    color: AppColors.canvasWhite,
  );

  static const TextStyle ribbonTab = TextStyle(
    fontFamily: uiFontFamily,
    fontFamilyFallback: uiFontFallbacks,
    fontSize: 12,
    fontWeight: FontWeight.w400,
    color: AppColors.textPrimary,
  );

  static const TextStyle ribbonTabActive = TextStyle(
    fontFamily: uiFontFamily,
    fontFamilyFallback: uiFontFallbacks,
    fontSize: 12,
    fontWeight: FontWeight.w600,
    color: AppColors.primary,
  );

  static const TextStyle ribbonGroupLabel = TextStyle(
    fontFamily: uiFontFamily,
    fontFamilyFallback: uiFontFallbacks,
    fontSize: 9,
    fontWeight: FontWeight.w500,
    letterSpacing: 0.1,
    height: 1.0,
    color: AppColors.textSecondary,
  );

  static const TextStyle ribbonButtonLabel = TextStyle(
    fontFamily: uiFontFamily,
    fontFamilyFallback: uiFontFallbacks,
    fontSize: 11,
    fontWeight: FontWeight.w500,
    color: AppColors.textPrimary,
  );

  static const TextStyle ribbonLargeButtonLabel = TextStyle(
    fontFamily: uiFontFamily,
    fontFamilyFallback: uiFontFallbacks,
    fontSize: 9.5,
    fontWeight: FontWeight.w500,
    height: 1.0,
    color: AppColors.textPrimary,
  );

  static const TextStyle dropdownLabel = TextStyle(
    fontFamily: uiFontFamily,
    fontFamilyFallback: uiFontFallbacks,
    fontSize: 11,
    fontWeight: FontWeight.w500,
    color: AppColors.textPrimary,
  );

  static const TextStyle sheetTab = TextStyle(
    fontFamily: uiFontFamily,
    fontFamilyFallback: uiFontFallbacks,
    fontSize: 11.5,
    fontWeight: FontWeight.w400,
    color: AppColors.textSecondary,
  );

  static const TextStyle sheetTabActive = TextStyle(
    fontFamily: uiFontFamily,
    fontFamilyFallback: uiFontFallbacks,
    fontSize: 11.5,
    fontWeight: FontWeight.w600,
    color: AppColors.textPrimary,
  );

  static const TextStyle statusBar = TextStyle(
    fontFamily: uiFontFamily,
    fontFamilyFallback: uiFontFallbacks,
    fontSize: 11,
    fontWeight: FontWeight.w400,
    color: AppColors.textSecondary,
  );

  static const TextStyle statusBarStat = TextStyle(
    fontFamily: uiFontFamily,
    fontFamilyFallback: uiFontFallbacks,
    fontSize: 11,
    fontWeight: FontWeight.w600,
    color: AppColors.textPrimary,
  );

  static const TextStyle headerLabel = TextStyle(
    fontFamily: uiFontFamily,
    fontFamilyFallback: uiFontFallbacks,
    fontSize: 11,
    fontWeight: FontWeight.w600,
    color: AppColors.textSecondary,
  );

  // Tabular & Formula Monospace Styles (JetBrains Mono)
  static const TextStyle cellText = TextStyle(
    fontFamily: monoFontFamily,
    fontFamilyFallback: monoFontFallbacks,
    fontSize: 12,
    fontWeight: FontWeight.w400,
    color: AppColors.textPrimary,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  static const TextStyle formulaInput = TextStyle(
    fontFamily: monoFontFamily,
    fontFamilyFallback: monoFontFallbacks,
    fontSize: 12,
    fontWeight: FontWeight.w400,
    color: AppColors.textPrimary,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  static const TextStyle nameBox = TextStyle(
    fontFamily: monoFontFamily,
    fontFamilyFallback: monoFontFallbacks,
    fontSize: 11,
    fontWeight: FontWeight.w700,
    color: AppColors.textPrimary,
    fontFeatures: [FontFeature.tabularFigures()],
  );
}
