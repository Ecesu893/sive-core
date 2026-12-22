
import 'package:flutter/material.dart';

enum AppTheme {
  original,
  light,
  nightProtection,
  warmPaper,
  highContrast,
}

extension AppThemeX on AppTheme {
  String get label {
    switch (this) {
      case AppTheme.original:
        return 'Varsayılan';
      case AppTheme.light:
        return 'Aydınlık Mod';
      case AppTheme.nightProtection:
        return 'Gece Koruma';
      case AppTheme.warmPaper:
        return 'Sıcak Kağıt';
      case AppTheme.highContrast:
        return 'Yüksek Kontrast';
    }
  }

  Color get background {
    switch (this) {
      case AppTheme.original:
        return const Color(0xFF0B1220);
      case AppTheme.light:
        return const Color(0xFFF4F7F9);
      case AppTheme.nightProtection:
        return const Color(0xFF120906);
      case AppTheme.warmPaper:
        return const Color(0xFFF4EFE6);
      case AppTheme.highContrast:
        return const Color(0xFF05070B);
    }
  }

  Color get card {
    switch (this) {
      case AppTheme.original:
        return const Color(0xFF162235);
      case AppTheme.light:
        return const Color(0xFFFFFFFF);
      case AppTheme.nightProtection:
        return const Color(0xFF22120C);
      case AppTheme.warmPaper:
        return const Color(0xFFEAE2D3);
      case AppTheme.highContrast:
        return const Color(0xFF0D1520);
    }
  }

  Color get primary {
    switch (this) {
      case AppTheme.original:
        return const Color(0xFF2EC4B6);
      case AppTheme.light:
        return const Color(0xFF0F766E);
      case AppTheme.nightProtection:
        return const Color(0xFFB45309);
      case AppTheme.warmPaper:
        return const Color(0xFF2D6A4F);
      case AppTheme.highContrast:
        return const Color(0xFF38BDF8);
    }
  }

  Color get accent {
    switch (this) {
      case AppTheme.original:
        return const Color(0xFF2EC4B6);
      case AppTheme.light:
        return const Color(0xFF0284C7);
      case AppTheme.nightProtection:
        return const Color(0xFFD97706);
      case AppTheme.warmPaper:
        return const Color(0xFF9A3412);
      case AppTheme.highContrast:
        return const Color(0xFFFACC15);
    }
  }

  ThemeData get themeData {
    final brightness =
        this == AppTheme.light || this == AppTheme.warmPaper
            ? Brightness.light
            : Brightness.dark;

    final scheme = ColorScheme.fromSeed(
      seedColor: primary,
      brightness: brightness,
    ).copyWith(
      primary: primary,
      secondary: accent,
      surface: card,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: background,
      cardColor: card,
      appBarTheme: AppBarTheme(
        backgroundColor: background,
        foregroundColor: brightness == Brightness.dark
            ? Colors.white
            : const Color(0xFF17212B),
      ),
    );
  }
}
