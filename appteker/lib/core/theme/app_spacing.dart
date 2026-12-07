import 'package:flutter/material.dart';

class AppSpacing {
  AppSpacing._();

  static const double s4 = 4.0;
  static const double s8 = 8.0;
  static const double s12 = 12.0;
  static const double s16 = 16.0;
  static const double s20 = 20.0;
  static const double s24 = 24.0;
  static const double s32 = 32.0;
  static const double s48 = 48.0;
  static const double s64 = 64.0;

  // Common Edge Insets
  static const EdgeInsets edgeInsetsAll8 = EdgeInsets.all(s8);
  static const EdgeInsets edgeInsetsAll16 = EdgeInsets.all(s16);
  static const EdgeInsets edgeInsetsAll24 = EdgeInsets.all(s24);
  
  static const EdgeInsets edgeInsetsH16 = EdgeInsets.symmetric(horizontal: s16);
  static const EdgeInsets edgeInsetsV16 = EdgeInsets.symmetric(vertical: s16);
}
