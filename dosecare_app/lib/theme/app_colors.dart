import 'package:flutter/material.dart';

/// DoseCare brand color palette, from the Week 2 UI/UX Design Specification.
/// Every color used in the app should come from this file rather than
/// being hardcoded inline, so the whole app stays visually consistent.
class AppColors {
  AppColors._();

  // Primary
  static const Color aquaSplash = Color(0xFF2FA9A0);
  static const Color deepAqua = Color(0xFF1F7A73);

  // Secondary
  static const Color dustyRose = Color(0xFFC98F92);
  static const Color deepRose = Color(0xFFA15F66);

  // Background / surface
  static const Color background = Color(0xFFFBF3E9); // Soft Cream Beige
  static const Color surface = Color(0xFFFFFBF5); // Warm Ivory

  // Text
  static const Color textPrimary = Color(0xFF2B2622); // Ink Charcoal
  static const Color textSecondary = Color(0xFF6E655D); // Warm Grey

  // Border / divider
  static const Color border = Color(0xFFE4D7C6); // Sand Line

  // Status colors
  static const Color success = Color(0xFF3F9163); // Sage Green
  static const Color warning = Color(0xFFC77B32); // Amber Clay
  static const Color error = Color(0xFFB84C3E); // Clay Red
  static const Color info = Color(0xFFDCEEEC); // Muted Aqua Tint

  // Disabled
  static const Color disabledFill = Color(0xFFD9D3CB);
  static const Color disabledText = Color(0xFFA8A199);

  // ---- Stitch "Serene Clinical Luxury" tokens (Week 4 Dashboard) ----
  static const Color plum = Color(0xFF352331); // Chocolate Plum
  static const Color chocolatePlum = plum;
  static const Color plumDeep = Color(0xFF1F0F1C);
  static const Color popcorn = Color(0xFFF8EAC6);
  static const Color popcornDeep = Color(0xFFEFE2BE);
  static const Color popcornInk = Color(0xFF211B05);
  static const Color olive = Color(0xFF675E42);
  static const Color cerulean = Color(0xFF3A88B5);
  static const Color ceruleanInk = Color(0xFF002C41);
  static const Color ceruleanTint = Color(0xFFE8F2F7);
  static const Color amber = Color(0xFFE5A93C);
  static const Color canvas = Color(0xFFF3EBDD); // warm cream page background
  static const Color card =
      Color(0xFFFFFBF5); // warm ivory card (never pure white)
  static const Color hairline = Color(0xFFE8E2E6);
  static const Color mutedFill = Color(0xFFEDE5D6);
  static const Color mutedText = Color(0xFF756871);
  static const Color fieldFill =
      Color(0xFFF8F1E6); // input fields on ivory cards
  static const Color inkPlum = Color(0xFF1F191D);
  static const Color iceFlow = Color(0xFFE5F0F2);
  static const Color inkBlue = Color(0xFF002C41);
  static const Color rootBeer = Color(0xFF191228);
}
