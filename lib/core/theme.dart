import 'package:flutter/material.dart';

/// 한국 전통 테마: 나무 질감을 살린 차분하고 고급스러운 색상
/// 주의: 쨍한 빨간색 계열은 사용하지 않음
class AppTheme {
  AppTheme._();

  /// 나무/대지 계열 (메인 배경·카드)
  static const Color woodDark = Color(0xFF5D4E37);
  static const Color woodMedium = Color(0xFF8B7355);
  static const Color woodLight = Color(0xFFB8956B);
  static const Color woodPale = Color(0xFFE8DCC8);

  /// 강조색: 진한 남색/갈색 (빨간색 대신)
  static const Color accentDeep = Color(0xFF3D2C1E);
  static const Color accentMedium = Color(0xFF6B5344);

  /// 글자·선
  static const Color textPrimary = Color(0xFF2C2416);
  static const Color textSecondary = Color(0xFF5D4E37);
  static const Color textOnDark = Color(0xFFE8DCC8);

  /// 말/캐릭터 색 (차분한 톤)
  static const Color pieceBlue = Color(0xFF4A6FA5);
  static const Color pieceGreen = Color(0xFF4A7C59);
  static const Color pieceAmber = Color(0xFFB8860B);
  static const Color pieceBrown = Color(0xFF8B6914);

  static ThemeData get theme {
    return ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.light(
        primary: woodMedium,
        secondary: accentMedium,
        surface: woodPale,
        error: const Color(0xFF8B4513),
        onPrimary: textOnDark,
        onSecondary: textOnDark,
        onSurface: textPrimary,
        onError: textOnDark,
      ),
      scaffoldBackgroundColor: woodPale,
      appBarTheme: const AppBarTheme(
        backgroundColor: woodDark,
        foregroundColor: textOnDark,
        elevation: 0,
      ),
      cardTheme: CardTheme(
        color: woodLight,
        elevation: 4,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: woodDark,
          foregroundColor: textOnDark,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: accentDeep,
          side: const BorderSide(color: woodDark),
        ),
      ),
    );
  }
}
