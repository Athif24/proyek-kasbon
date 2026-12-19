import 'package:flutter/material.dart';

import 'app_colors.dart';

class AppTextStyles {
  AppTextStyles._();

  /// Font bawaan isi/label/tombol. Dipakai sebagai ThemeData.fontFamily.
  static const String bodyFontFamily = 'Poppins';

  /// Font tampilan untuk judul layar, angka besar, dan brand "Kasbon".
  /// Dipakai selektif (bukan default tema) agar aman terhadap glyph terbatas.
  static const String displayFontFamily = 'PixelifySans';

  static const TextStyle heading = TextStyle(
    fontFamily: bodyFontFamily,
    fontSize: 24,
    fontWeight: FontWeight.w700,
    color: AppColors.arang,
    height: 1.3,
  );

  static const TextStyle title = TextStyle(
    fontFamily: bodyFontFamily,
    fontSize: 18,
    fontWeight: FontWeight.w700,
    color: AppColors.arang,
    height: 1.3,
  );

  static const TextStyle displayTitle = TextStyle(
    fontFamily: displayFontFamily,
    fontSize: 20,
    fontWeight: FontWeight.w700,
    color: AppColors.arang,
    height: 1.2,
  );

  static const TextStyle body = TextStyle(
    fontFamily: bodyFontFamily,
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: AppColors.arang,
    height: 1.5,
  );

  static const TextStyle bodyMedium = TextStyle(
    fontFamily: bodyFontFamily,
    fontSize: 14,
    fontWeight: FontWeight.w500,
    color: AppColors.arang,
    height: 1.5,
  );

  static const TextStyle label = TextStyle(
    fontFamily: bodyFontFamily,
    fontSize: 12,
    fontWeight: FontWeight.w500,
    color: AppColors.abuTeks,
    height: 1.4,
  );

  static const TextStyle button = TextStyle(
    fontFamily: bodyFontFamily,
    fontSize: 14,
    fontWeight: FontWeight.w700,
    height: 1.2,
  );

  static const TextStyle caption = TextStyle(
    fontFamily: bodyFontFamily,
    fontSize: 12,
    fontWeight: FontWeight.w400,
    color: AppColors.abuTeks,
    height: 1.4,
  );

  static const TextStyle displayBrand = TextStyle(
    fontFamily: displayFontFamily,
    fontSize: 22,
    fontWeight: FontWeight.w700,
    color: AppColors.arang,
    height: 1.2,
  );

  static const TextStyle displayAmount = TextStyle(
    fontFamily: displayFontFamily,
    fontSize: 30,
    fontWeight: FontWeight.w700,
    color: AppColors.emas,
    height: 1.2,
  );

  static const TextStyle displayAmountSmall = TextStyle(
    fontFamily: displayFontFamily,
    fontSize: 28,
    fontWeight: FontWeight.w700,
    height: 1.2,
  );
}
