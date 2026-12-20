import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'app_text_styles.dart';

/// Token desain tunggal untuk widget kustom sesuai docs/desain/DESAIN-UI.md.
/// Angka tidak boleh ditulis langsung di layar; pakai konstanta di sini.
class AppDimens {
  AppDimens._();

  static const double screenPadding = 20;
  static const double headerTop = 28;
  static const double heroMarginVertical = 8;

  static const double cardRadius = 24;
  static const double heroRadius = 28;
  static const double rowRadius = 20;
  static const double inputRadius = 14;
  static const double buttonRadius = 18;
  static const double segmentOuterRadius = 18;
  static const double segmentInnerRadius = 14;
  static const double pillRadius = 99;
  static const double roundButtonRadius = 22;
  static const double avatarRadius = 22;
  static const double sheetTopRadius = 28;
  static const double heroTileRadius = 16;

  static const double cardPadding = 16;
  static const double heroPadding = 22;
  static const double rowPadding = 14;
  static const double heroTilePadding = 12;

  static const double rowSpacing = 10;
  /// Kolom kanan baris daftar maksimal 40% lebar baris, bukan px tetap.
  static const double listTrailingMaxFraction = 0.4;
  static const double listTrailingFallbackWidth = 128;
  static const double tinyGap = 4;
  static const double smallGap = 6;
  static const double mediumGap = 8;
  static const double heroGap = 12;
  static const double sectionGap = 24;
  static const double cardGap = 16;
  static const double screenBottomPadding = 96;

  static const double touchTarget = 44;
  static const double roundButtonSize = 44;
  static const double roundIconSize = 22;
  static const double avatarSize = 44;
  static const double avatarFontSize = 13;
  static const double fieldHeight = 48;
  static const double fieldPaddingHorizontal = 14;
  static const double buttonHeight = 54;
  static const double filterChipHeight = 40;
  static const double filterChipPaddingHorizontal = 14;
  static const double pillPaddingHorizontal = 9;
  static const double pillPaddingVertical = 4;
  static const double progressHeight = 6;
  static const double dividerHeight = 1;
  static const double borderWidth = 1;
  static const double strongBorderWidth = 1.5;

  static const double segmentPadding = 4;
  static const double segmentGap = 4;
  static const double segmentItemHeight = 44;

  static const double navSide = 16;
  static const double navBottom = 20;
  static const double navHeight = 68;
  static const double navRadius = 34;
  static const double navHorizontalPadding = 10;
  static const double navCapsuleHorizontal = 16;
  static const double navCapsuleRadius = 22;
  static const double navPlusSize = 48;
  static const double navIconSize = 22;
  static const double navPlusIconSize = 24;

  static const double heroLabelGap = 4;
  static const double heroAmountGap = 16;
  static const double heroTileGap = 12;
  static const double heroDotSize = 8;

  static const double emptyCircle = 96;
  static const double emptyIcon = 40;

  static const double switchWidth = 46;
  static const double switchHeight = 28;
  static const double switchKnob = 22;
}

class AppShadows {
  AppShadows._();

  /// 0 2px 10px rgba(30,27,22,0.05).
  static const List<BoxShadow> card = [
    BoxShadow(
      offset: Offset(0, 2),
      blurRadius: 10,
      color: Color(0x0D1E1B16),
    ),
  ];

  /// 0 2px 8px rgba(30,27,22,0.08).
  static const List<BoxShadow> roundButton = [
    BoxShadow(
      offset: Offset(0, 2),
      blurRadius: 8,
      color: Color(0x141E1B16),
    ),
  ];
}

/// Tipografi sesuai tabel "Spesifikasi Desain UI Kasbon".
class AppTypography {
  AppTypography._();

  static const TextStyle screenTitle = TextStyle(
    fontFamily: AppTextStyles.displayFontFamily,
    fontSize: 26,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.5,
    color: AppColors.arang,
    height: 1.2,
  );

  static const TextStyle brand = TextStyle(
    fontFamily: AppTextStyles.displayFontFamily,
    fontSize: 22,
    fontWeight: FontWeight.w800,
    color: AppColors.arang,
    height: 1.2,
  );

  static const TextStyle heroAmount = TextStyle(
    fontFamily: AppTextStyles.displayFontFamily,
    fontSize: 34,
    fontWeight: FontWeight.w800,
    color: AppColors.putih,
    height: 1.1,
  );

  static const TextStyle heroLabel = TextStyle(
    fontFamily: AppTextStyles.bodyFontFamily,
    fontSize: 13,
    fontWeight: FontWeight.w500,
    color: AppColors.teksAtasGelapSekunder,
    height: 1.4,
  );

  static const TextStyle heroAmountSmall = TextStyle(
    fontFamily: AppTextStyles.bodyFontFamily,
    fontSize: 15,
    fontWeight: FontWeight.w700,
    color: AppColors.putih,
    height: 1.3,
  );

  static const TextStyle formAmount = TextStyle(
    fontFamily: AppTextStyles.displayFontFamily,
    fontSize: 30,
    fontWeight: FontWeight.w800,
    color: AppColors.arang,
    height: 1.1,
  );

  static const TextStyle detailSisa = TextStyle(
    fontFamily: AppTextStyles.displayFontFamily,
    fontSize: 34,
    fontWeight: FontWeight.w800,
    color: AppColors.arang,
    height: 1.1,
  );

  static const TextStyle sectionTitle = TextStyle(
    fontFamily: AppTextStyles.bodyFontFamily,
    fontSize: 16,
    fontWeight: FontWeight.w800,
    color: AppColors.arang,
    height: 1.3,
  );

  static const TextStyle listName = TextStyle(
    fontFamily: AppTextStyles.bodyFontFamily,
    fontSize: 15,
    fontWeight: FontWeight.w700,
    color: AppColors.teksUtama,
    height: 1.3,
  );

  static const TextStyle listAmount = TextStyle(
    fontFamily: AppTextStyles.bodyFontFamily,
    fontSize: 15,
    fontWeight: FontWeight.w800,
    color: AppColors.teksUtama,
    height: 1.3,
  );

  static const TextStyle secondary = TextStyle(
    fontFamily: AppTextStyles.bodyFontFamily,
    fontSize: 13,
    fontWeight: FontWeight.w500,
    color: AppColors.teksSekunder,
    height: 1.4,
  );

  static const TextStyle pill = TextStyle(
    fontFamily: AppTextStyles.bodyFontFamily,
    fontSize: 11,
    fontWeight: FontWeight.w700,
    height: 1.2,
  );

  static const TextStyle fieldLabel = TextStyle(
    fontFamily: AppTextStyles.bodyFontFamily,
    fontSize: 12,
    fontWeight: FontWeight.w700,
    color: AppColors.teksSekunder,
    height: 1.4,
  );

  static const TextStyle fieldContent = TextStyle(
    fontFamily: AppTextStyles.bodyFontFamily,
    fontSize: 15,
    fontWeight: FontWeight.w600,
    color: AppColors.teksUtama,
    height: 1.4,
  );

  static const TextStyle button = TextStyle(
    fontFamily: AppTextStyles.bodyFontFamily,
    fontSize: 15,
    fontWeight: FontWeight.w800,
    height: 1.2,
  );

  static const TextStyle navActive = TextStyle(
    fontFamily: AppTextStyles.bodyFontFamily,
    fontSize: 13,
    fontWeight: FontWeight.w700,
    color: AppColors.arang,
    height: 1.2,
  );

  static const TextStyle emptyTitle = TextStyle(
    fontFamily: AppTextStyles.bodyFontFamily,
    fontSize: 18,
    fontWeight: FontWeight.w700,
    color: AppColors.teksUtama,
    height: 1.3,
  );
}
