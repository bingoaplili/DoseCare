import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'app_colors.dart';

/// DoseCare typography system, from the Week 2 UI/UX Design Specification.
/// Manrope is used for headings/emphasis, Inter for dense body text.
class AppTextStyles {
  AppTextStyles._();

  static TextStyle get display => GoogleFonts.manrope(
        fontSize: 32,
        fontWeight: FontWeight.w800,
        color: AppColors.textPrimary,
      );

  static TextStyle get pageHeading => GoogleFonts.manrope(
        fontSize: 26,
        fontWeight: FontWeight.w700,
        color: AppColors.textPrimary,
      );

  static TextStyle get sectionHeading => GoogleFonts.manrope(
        fontSize: 19,
        fontWeight: FontWeight.w600,
        color: AppColors.textPrimary,
      );

  static TextStyle get body => GoogleFonts.inter(
        fontSize: 15,
        fontWeight: FontWeight.w400,
        color: AppColors.textPrimary,
        height: 1.45,
      );

  static TextStyle get bodyEmphasis => GoogleFonts.inter(
        fontSize: 15,
        fontWeight: FontWeight.w600,
        color: AppColors.textPrimary,
        height: 1.45,
      );

  static TextStyle get small => GoogleFonts.inter(
        fontSize: 12.5,
        fontWeight: FontWeight.w400,
        color: AppColors.textSecondary,
      );

  static TextStyle get buttonText => GoogleFonts.manrope(
        fontSize: 15,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.2,
        color: Colors.white,
      );

  static TextStyle get label => GoogleFonts.inter(
        fontSize: 12.5,
        fontWeight: FontWeight.w500,
        color: AppColors.textSecondary,
      );

  static TextStyle get navText => GoogleFonts.manrope(
        fontSize: 11.5,
        fontWeight: FontWeight.w600,
      );

  static TextStyle get errorText => GoogleFonts.inter(
        fontSize: 12.5,
        fontWeight: FontWeight.w500,
        color: AppColors.error,
      );

  // ---- Stitch typography helpers (Week 4 Dashboard) ----
  /// Plus Jakarta Sans: headlines, numbers, labels.
  static TextStyle jakarta({
    double size = 14,
    FontWeight weight = FontWeight.w600,
    Color color = AppColors.inkPlum,
    double? letterSpacing,
    double? height,
  }) =>
      GoogleFonts.plusJakartaSans(
        fontSize: size,
        fontWeight: weight,
        color: color,
        letterSpacing: letterSpacing,
        height: height,
      );

  /// Inter: body copy and instructions.
  static TextStyle interText({
    double size = 14,
    FontWeight weight = FontWeight.w400,
    Color color = AppColors.mutedText,
    double? height,
  }) =>
      GoogleFonts.inter(
        fontSize: size,
        fontWeight: weight,
        color: color,
        height: height,
      );
}
