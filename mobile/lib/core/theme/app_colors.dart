import 'package:flutter/material.dart';

/// Brand palette sampled directly from the i4Matrix logo.
abstract final class AppColors {
  // Logo colours
  static const blue = Color(0xFF1E88C7); // "i4" + left pieces
  static const primary = blue; // alias used by the Online Work screens
  static const blueDeep = Color(0xFF0D5C94);
  static const cyan = Color(0xFF0BA0D3);
  static const green = Color(0xFF76B43A); // "Matrix"
  static const greenDark = Color(0xFF5A9426); // green for text on white
  static const lime = Color(0xFF99BC39);
  static const amber = Color(0xFFEDA324);
  static const amberDark = Color(0xFFC07E0A); // amber for text on white
  static const orange = Color(0xFFEB5A23);
  static const magenta = Color(0xFFDA1C7D);

  // Neutrals
  static const ink = Color(0xFF0F1B2D);
  static const body = Color(0xFF4A5A72);
  static const muted = Color(0xFF8A97AB);
  static const line = Color(0xFFE3E9F1);
  static const field = Color(0xFFF3F6FA);
  static const canvas = Color(0xFFF4F7FB);
  static const navy = Color(0xFF0A2C4E); // deepest header tone
  static const error = Color(0xFFD7264F);
  static const success = green;

  /// Navy → brand blue: calm, premium headers.
  static const headerGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [navy, blueDeep, blue],
  );

  /// Primary call-to-action: a restrained deep-to-brand blue.
  static const buttonGradient = LinearGradient(
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
    colors: [blueDeep, blue],
  );

  /// Blue → green, mirrors the "i4Matrix" wordmark.
  static const wordmarkGradient = LinearGradient(
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
    colors: [blue, green],
  );

  /// All logo colours in sequence, for accent strips and progress bars.
  static const spectrum = LinearGradient(
    colors: [cyan, blue, green, amber, orange, magenta],
  );
}
