import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

class AppColors {
  static const teal = Color(0xFF0E7C86);
  static const tealDark = Color(0xFF0A4F5C);
  static const mint = Color(0xFF2DD4BF);
  static const indigo = Color(0xFF4F46E5);
  static const low = Color(0xFF16A34A);
  static const medium = Color(0xFFF59E0B);
  static const high = Color(0xFFDC2626);
  static const unknown = Color(0xFF7C3AED);
  static const aqua = Color(0xFF22D3EE);
  static const rose = Color(0xFFEC4899);
  static const gradient = LinearGradient(
    colors: [Color(0xFF0A4F5C), Color(0xFF0E7C86), Color(0xFF14B8A6)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static Color risk(String? r) => switch (r) {
        'low' => low,
        'medium' => medium,
        'high' => high,
        _ => unknown
      };
  static Color status(String? s) => switch (s) {
        'accepted' ||
        'approved' ||
        'completed' ||
        'reviewed' ||
        'confirmed' =>
          low,
        'pending' || 'rescheduled' || 'modified' => medium,
        'rejected' || 'cancelled' => high,
        _ => unknown,
      };
}

ThemeData buildTheme(Brightness b) {
  final scheme = ColorScheme.fromSeed(seedColor: AppColors.teal, brightness: b);
  final dark = b == Brightness.dark;
  final base =
      ThemeData(useMaterial3: true, colorScheme: scheme, brightness: b);
  OutlineInputBorder border(Color c, [double w = 1]) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: c, width: w));
  return base.copyWith(
    textTheme: GoogleFonts.plusJakartaSansTextTheme(base.textTheme),
    scaffoldBackgroundColor:
        dark ? const Color(0xFF0E1517) : const Color(0xFFF2F7F8),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: dark ? const Color(0xFF1B2629) : const Color(0xFFF6FAFA),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: border(Colors.transparent),
      enabledBorder: border(dark ? Colors.white12 : const Color(0xFFD9E5E8)),
      focusedBorder: border(scheme.primary, 1.8),
      errorBorder: border(scheme.error),
      focusedErrorBorder: border(scheme.error, 1.8),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: const TextStyle(fontWeight: FontWeight.w600),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
    scrollbarTheme: ScrollbarThemeData(
        thickness: MaterialStateProperty.all(6.0),
        radius: const Radius.circular(8)),
    dividerColor: dark ? Colors.white12 : const Color(0xFFE3ECEE),
  );
}

final themeModeProvider = StateProvider<ThemeMode>((ref) => ThemeMode.light);
