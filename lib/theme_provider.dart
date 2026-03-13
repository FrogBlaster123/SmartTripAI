import 'package:flutter/material.dart';

// 1. We create a Notifier that our app can listen to.
//    We MUST use ChangeNotifier, not ValueNotifier, because
//    we are using ChangeNotifierProvider in main.dart.
class ThemeNotifier extends ChangeNotifier {

  // 2. We store the theme mode in a private variable
  ThemeMode _themeMode = ThemeMode.system;

  // 3. We create a "getter" so other parts of the app can read the value
  ThemeMode get themeMode => _themeMode;

  // 4. This is the function our Switch will call
  void toggleTheme(bool isDarkMode) {
    _themeMode = isDarkMode ? ThemeMode.dark : ThemeMode.light;

    // 5. We MUST call notifyListeners() to tell the app to rebuild
    notifyListeners();
  }
}

