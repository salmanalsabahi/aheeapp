import 'package:flutter/material.dart';

class AppColors {
  AppColors._();

  // Core Colors
  static const Color primary = Color(0xFF1E78D6);
  static const Color secondary = Color(0xFF00B4D8);
  
  // Background & Surface
  static const Color background = Color(0xFFF8FAFC);
  static const Color surface = Color(0xFFFFFFFF);

  // Text Colors
  static const Color textPrimary = Color(0xFF1E293B);
  static const Color textSecondary = Color(0xFF64748B);

  // Status & Semantic Colors
  static const Color statusActive = Color(0xFF10B981);
  static const Color statusEndingSoon = Color(0xFFF59E0B);
  static const Color statusWarning = statusEndingSoon;
  static const Color statusExpired = Color(0xFFEF4444);
  static const Color statusCompleted = Color(0xFF3B82F6);
  static const Color statusPaused = Color(0xFF94A3B8);

  // Semantic Aliases
  static const Color success = statusActive;
  static const Color warning = statusEndingSoon;
  static const Color error = statusExpired;
}
