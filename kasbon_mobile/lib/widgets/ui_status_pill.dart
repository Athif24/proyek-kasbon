import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_tokens.dart';

enum UiPillTone { terlambat, aktif, netral }

/// Pill status: Terlambat merah muda, Aktif/Lunas krem, netral abu.
class UiStatusPill extends StatelessWidget {
  const UiStatusPill({
    super.key,
    required this.label,
    required this.tone,
  });

  final String label;
  final UiPillTone tone;

  @override
  Widget build(BuildContext context) {
    final latar = switch (tone) {
      UiPillTone.terlambat => AppColors.avatar2Bg,
      UiPillTone.aktif => AppColors.avatar1Bg,
      UiPillTone.netral => AppColors.pillNetral,
    };
    final teks = switch (tone) {
      UiPillTone.terlambat => AppColors.avatar2Teks,
      UiPillTone.aktif => AppColors.avatar1Teks,
      UiPillTone.netral => AppColors.pillNetralTeks,
    };

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppDimens.pillPaddingHorizontal,
        vertical: AppDimens.pillPaddingVertical,
      ),
      decoration: BoxDecoration(
        color: latar,
        borderRadius: BorderRadius.circular(AppDimens.pillRadius),
      ),
      child: Text(
        label,
        style: AppTypography.pill.copyWith(color: teks),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }
}
