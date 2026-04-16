import 'package:flutter/material.dart';

class AppTheme {
  // Brand Colors
  static const Color obsidian = Color(0xFF08080C);
  static const Color surface = Color(0xFF14141A);
  static const Color primary = Color(0xFF8B5CF6); // Modern Violet
  static const Color secondary = Color(0xFF06B6D4); // Cyan
  static const Color accent = Color(0xFFF43F5E); // Rose
  
  // Text Colors
  static const Color textHigh = Color(0xFFF8FAFC);
  static const Color textMed = Color(0xFF94A3B8);
  static const Color textLow = Color(0xFF475569);
  
  // Neon Accents
  static const Color neonPurple = Color(0xFFC084FC);
  static const Color neonCyan = Color(0xFF22D3EE);
  
  // Glassmorphism
  static Color glassBg = Colors.white.withOpacity(0.05);
  static Color glassBorder = Colors.white.withOpacity(0.1);

  static const Color darkBg = obsidian;

  static ThemeData get darkTheme {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: obsidian,
      primaryColor: primary,
      colorScheme: ColorScheme.fromSeed(
        seedColor: primary,
        brightness: Brightness.dark,
        surface: surface,
        primary: primary,
        secondary: secondary,
        error: accent,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        titleTextStyle: TextStyle(
          color: textHigh,
          fontSize: 20,
          fontWeight: FontWeight.w800,
          letterSpacing: 2.0,
        ),
      ),
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: Color(0xFF0D0D12),
        selectedItemColor: primary,
        unselectedItemColor: textLow,
        type: BottomNavigationBarType.fixed,
        elevation: 0,
        selectedLabelStyle: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
      ),
      textTheme: const TextTheme(
        headlineLarge: TextStyle(color: textHigh, fontWeight: FontWeight.w900, letterSpacing: -1.0),
        headlineMedium: TextStyle(color: textHigh, fontWeight: FontWeight.w800),
        bodyLarge: TextStyle(color: textHigh, fontSize: 16),
        bodyMedium: TextStyle(color: textMed, fontSize: 14),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 18),
          elevation: 0,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Color(0xFF1A1A24),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(24),
          borderSide: BorderSide.none,
        ),
        hintStyle: const TextStyle(color: textLow),
        contentPadding: const EdgeInsets.all(24),
      ),
    );
  }
}
