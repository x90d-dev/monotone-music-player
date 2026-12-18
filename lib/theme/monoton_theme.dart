import 'package:flutter/material.dart';

class MonotonTheme {
  static const Color obsidian = Color(0xFF0A0D13);
  static const Color surface = Color(0xFF10141D);
  static const Color card = Color(0xFF161B26);
  static const Color cardLight = Color(0xFF1F2636);
  static const Color border = Color(0xFF283042);
  static const Color hairline = Color(0x18FFFFFF);
  static const Color glass = Color(0xDC10141E);

  static const Color copper = Color(0xFFF0A840);
  static const Color copperSoft = Color(0xFFFFCA6C);
  static const Color copperGlow = Color(0x28F0A840);

  static const Color cream = Color(0xFFFFF2DC);
  static const Color textPrimary = Color(0xFFF6F4F0);
  static const Color textSecondary = Color(0xFF9EA4B4);
  static const Color textMuted = Color(0xFF636A7B);

  static const Color spectrumRose = Color(0xFFE05D7E);
  static const Color spectrumSky = Color(0xFF5CA8E6);
  static const Color spectrumViolet = Color(0xFF8C7AE6);

  static const Color success = Color(0xFF4ADE80);
  static const Color danger = Color(0xFFEF6461);

  static ThemeData get darkTheme {
    return ThemeData(
      brightness: Brightness.dark,
      useMaterial3: true,
      scaffoldBackgroundColor: obsidian,
      primaryColor: copper,
      splashFactory: InkSparkle.splashFactory,
      colorScheme: const ColorScheme.dark(
        primary: copper,
        secondary: cream,
        surface: surface,
        onPrimary: obsidian,
        onSecondary: obsidian,
        onSurface: textPrimary,
        error: danger,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: textPrimary,
          fontSize: 22,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.4,
        ),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: copper,
        inactiveTrackColor: const Color(0xFF252C3B),
        thumbColor: copperSoft,
        overlayColor: copperGlow,
        trackHeight: 3.0,
        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6.5),
        overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
      ),
      dividerTheme: const DividerThemeData(
        color: hairline,
        thickness: 1,
        space: 1,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: cardLight,
        contentTextStyle: const TextStyle(
          color: textPrimary,
          fontSize: 13,
          fontWeight: FontWeight.w500,
        ),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: hairline),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: const Color(0xFF1A202D),
        surfaceTintColor: Colors.transparent,
        elevation: 16,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: hairline),
        ),
        textStyle: const TextStyle(
          color: textPrimary,
          fontSize: 13,
          fontWeight: FontWeight.w500,
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: card,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: const BorderSide(color: hairline),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return obsidian;
          return textSecondary;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return copper;
          return cardLight;
        }),
        trackOutlineColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return Colors.transparent;
          return border;
        }),
      ),
    );
  }
}
