import 'package:flutter/material.dart';

abstract final class AppColors {
  static const Color primary = Color(0xFF1B8A5A);
  static const Color primaryDark = Color(0xFF0F5C3B);
  static const Color accent = Color(0xFFFFB300);

  /// Text on [accent] backgrounds, e.g. reward chips.
  static const Color accentDark = Color(0xFF8A6100);
  static const Color background = Color(0xFFF6F8F7);
  static const Color surface = Colors.white;
  static const Color border = Color(0xFFE2E6E4);
  static const Color textPrimary = Color(0xFF1A1C1B);
  static const Color textSecondary = Color(0xFF5F6662);
  static const Color error = Color(0xFFD32F2F);
  static const Color streak = Color(0xFFFF7A1A);

  static const LinearGradient primaryGradient = LinearGradient(
    colors: [primary, primaryDark],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
}
