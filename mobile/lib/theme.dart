import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Couleurs de la charte SmartAgri (identiques à l'interface web).
class AppColors {
  static const bg = Color(0xFFF5F3EC);
  static const surface = Color(0xFFFFFFFF);
  static const surface2 = Color(0xFFFBFAF6);
  static const surface3 = Color(0xFFF7F5EF);
  static const line = Color(0xFFE3DFD3);
  static const line2 = Color(0xFFEEEBE2);
  static const field = Color(0xFFD6D1C2);
  static const ink = Color(0xFF1C2420);
  static const ink2 = Color(0xFF3E4943);
  static const muted = Color(0xFF5B655F);
  static const green900 = Color(0xFF17352A);
  static const green700 = Color(0xFF2F6B4F);
  static const green300 = Color(0xFF9CC5AC);
  static const green100 = Color(0xFFE4EEE7);
  static const ochre500 = Color(0xFFC98D45);
  static const ochre300 = Color(0xFFE9D6AC);
  static const ochre100 = Color(0xFFF4E9D2);
  static const ochre900 = Color(0xFF3B2A12);
  static const red700 = Color(0xFFA63D2F);
  static const red100 = Color(0xFFF5E1D8);
  static const blue700 = Color(0xFF2C5A85);
  static const sidebarText = Color(0xFFC9D8CF);
  static const sidebarMuted = Color(0xFFA9C2B4);
}

TextStyle titleStyle(double size, {Color color = AppColors.ink}) =>
    GoogleFonts.sora(fontSize: size, fontWeight: FontWeight.w700, color: color, letterSpacing: -0.4, height: 1.2);

ThemeData buildTheme() {
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(
      seedColor: AppColors.green900,
      primary: AppColors.green900,
      secondary: AppColors.ochre500,
      surface: AppColors.surface,
      error: AppColors.red700,
    ),
    scaffoldBackgroundColor: AppColors.bg,
  );
  final text = GoogleFonts.interTextTheme(base.textTheme).apply(bodyColor: AppColors.ink, displayColor: AppColors.ink);
  OutlineInputBorder border(Color c, [double w = 1]) =>
      OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: c, width: w));
  return base.copyWith(
    textTheme: text,
    appBarTheme: AppBarTheme(
      backgroundColor: AppColors.surface2,
      foregroundColor: AppColors.ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      titleTextStyle: titleStyle(18),
      shape: const Border(bottom: BorderSide(color: AppColors.line)),
    ),
    cardTheme: CardThemeData(
      color: AppColors.surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: AppColors.line)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      border: border(AppColors.field),
      enabledBorder: border(AppColors.field),
      focusedBorder: border(AppColors.green700, 2),
      labelStyle: const TextStyle(color: AppColors.ink2),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.green900,
        foregroundColor: Colors.white,
        minimumSize: const Size(44, 48),
        padding: const EdgeInsets.symmetric(horizontal: 18),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        textStyle: GoogleFonts.inter(fontWeight: FontWeight.w600, fontSize: 14),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.ink,
        minimumSize: const Size(44, 44),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        side: const BorderSide(color: AppColors.field),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        textStyle: GoogleFonts.inter(fontWeight: FontWeight.w600, fontSize: 14),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: AppColors.surface,
      indicatorColor: AppColors.green100,
      labelTextStyle: WidgetStatePropertyAll(GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w600)),
    ),
    dialogTheme: const DialogThemeData(backgroundColor: AppColors.surface, surfaceTintColor: Colors.transparent),
    bottomSheetTheme: const BottomSheetThemeData(backgroundColor: AppColors.surface, surfaceTintColor: Colors.transparent),
    popupMenuTheme: const PopupMenuThemeData(color: AppColors.surface, surfaceTintColor: Colors.transparent),
    dividerTheme: const DividerThemeData(color: AppColors.line2, thickness: 1, space: 1),
    snackBarTheme: const SnackBarThemeData(backgroundColor: AppColors.ink, behavior: SnackBarBehavior.floating),
  );
}
