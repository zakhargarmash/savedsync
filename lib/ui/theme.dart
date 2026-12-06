import 'package:flutter/material.dart';

/// Tokens from the approved concept (dark theme).
class C {
  static const bg = Color(0xFF1C1D20);
  static const surface = Color(0xFF26282C);
  static const surface2 = Color(0xFF2F3136);
  static const border = Color(0xFF3A3D42);
  static const text = Color(0xFFF2F3F5);
  static const text2 = Color(0xFFA9ADB4);
  static const text3 = Color(0xFF878C94);
  static const accent = Color(0xFF3DC9A8);
  static const onAccent = Color(0xFF10201C);
  static const error = Color(0xFFFF8A8A);
}

const fontFamily = 'Segoe UI Variable Text';
const fontFallback = ['Segoe UI', 'Arial'];

TextStyle ts(double size, {FontWeight w = FontWeight.w400, Color c = C.text, double? h}) =>
    TextStyle(
        fontFamily: fontFamily,
        fontFamilyFallback: fontFallback,
        fontSize: size,
        fontWeight: w,
        color: c,
        height: h);

ThemeData buildTheme() => ThemeData(
      brightness: Brightness.dark,
      scaffoldBackgroundColor: C.bg,
      fontFamily: fontFamily,
      fontFamilyFallback: fontFallback,
      colorScheme: const ColorScheme.dark(primary: C.accent, surface: C.bg, error: C.error),
      textSelectionTheme: const TextSelectionThemeData(cursorColor: C.accent),
      splashFactory: InkSparkle.splashFactory,
    );
