import 'package:flutter/material.dart';

class AppTheme {
  // Brand Colors
  static const Color primary = Color(0xFF8B5CF6); // Modern Violet
  static const Color secondary = Color(0xFF06B6D4); // Cyan
  static const Color accent = Color(0xFFF43F5E); // Rose
  
  // Light Theme Colors
  static const Color background = Color(0xFFF8FAFC);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color textHigh = Color(0xFF1E293B);
  static const Color textMed = Color(0xFF64748B);
  static const Color textLow = Color(0xFF94A3B8);
  
  // Glassmorphism
  static Color get glassBg => primary.withValues(alpha: 0.08);
  static Color get glassBorder => primary.withValues(alpha: 0.15);
  
  // Legacy aliases
  static const Color darkBg = background;
  static const Color obsidian = background;
  static const Color neonPurple = primary;
  static const Color neonCyan = secondary;

  static ThemeData get lightTheme {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      scaffoldBackgroundColor: background,
      primaryColor: primary,
      colorScheme: ColorScheme.fromSeed(
        seedColor: primary,
        brightness: Brightness.light,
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
        iconTheme: IconThemeData(color: textHigh),
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: surface,
        selectedItemColor: primary,
        unselectedItemColor: textLow,
        type: BottomNavigationBarType.fixed,
        elevation: 8,
        selectedLabelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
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
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 18),
          elevation: 2,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
        hintStyle: const TextStyle(color: textLow),
        contentPadding: const EdgeInsets.all(24),
      ),
      cardTheme: CardThemeData(
        color: surface,
        elevation: 2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      ),
    );
  }
  
  // Keep darkTheme as alias to lightTheme
  static ThemeData get darkTheme => lightTheme;
}
