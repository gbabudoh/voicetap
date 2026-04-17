import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ThemeService extends ChangeNotifier {
  // Always light mode
  ThemeMode get themeMode => ThemeMode.light;
  bool get isDarkMode => false;
  
  Future<void> setThemeMode(ThemeMode mode) async {}
  Future<void> toggleTheme() async {}
}
