import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_tokens.dart';
import 'ui_card.dart';
import 'ui_progress_bar.dart';
import 'ui_status_pill.dart';

/// Baris daftar: avatar 44, teks fleksibel, nominal kanan, pill, progres opsional.
class UiListRow extends StatelessWidget {
  const UiListRow({
    super.key,
    required this.nama,
    required this.sekunder,
    required this.nominal,
    required this.nominalColor,
    required this.status,
    required this.statusTone,
    this.progres,
    this.progresColor,
    this.onTap,
  });

  final String nama;
  final String sekunder;
  final String nominal;
  final Color nominalColor;
  final String status;
  final UiPillTone statusTone;
  final double? progres;
  final Color? progresColor;
  final VoidCallback? onTap;

  static String inisial(String nama) {
    final kata = nama.trim().split(RegExp(r'\s+')).where((s) => s.isNotEmpty);
    if (kata.isEmpty) return '?';
    return kata.take(2).map((s) => s[0].toUpperCase()).join();
  }

  static int _indeksAvatar(String nama) =>
      nama.codeUnits.fold(0, (jumlah, kode) => jumlah + kode).abs() % 3;

  @override
  Widget build(BuildContext context) {
    final indeks = _indeksAvatar(nama);
    final avatarBg = [
      AppColors.avatar1Bg,
      AppColors.avatar2Bg,
      AppColors.avatar3Bg,
    ][indeks];
    final avatarTeks = [
      AppColors.avatar1Teks,
      AppColors.avatar2Teks,
      AppColors.avatar3Teks,
    ][indeks];

    return LayoutBuilder(
      builder: (context, constraints) {
        final maksTrailing = constraints.hasBoundedWidth
            ? constraints.maxWidth * AppDimens.listTrailingMaxFraction
            : AppDimens.listTrailingFallbackWidth;
        return UiCard(
          padding: const EdgeInsets.all(AppDimens.rowPadding),
          onTap: onTap,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: AppDimens.avatarSize,
                height: AppDimens.avatarSize,
                decoration: BoxDecoration(
                  color: avatarBg,
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: Text(
                    inisial(nama),
                    style: AppTypography.secondary.copyWith(
                      fontSize: AppDimens.avatarFontSize,
                      fontWeight: FontWeight.w700,
                      color: avatarTeks,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AppDimens.mediumGap),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      nama,
                      style: AppTypography.listName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: AppDimens.heroLabelGap),
                    Text(
                      sekunder,
                      style: AppTypography.secondary,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (progres != null) ...[
                      const SizedBox(height: AppDimens.mediumGap),
                      UiProgressBar(
                        value: progres!,
                        color: progresColor ?? nominalColor,
                        semanticLabel: 'Progres pembayaran',
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: AppDimens.mediumGap),
              ConstrainedBox(
                key: const Key('ui-list-row-trailing'),
                constraints: BoxConstraints(maxWidth: maksTrailing),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: Text(
                        nominal,
                        style: AppTypography.listAmount.copyWith(
                          color: nominalColor,
                        ),
                        maxLines: 1,
                      ),
                    ),
                    const SizedBox(height: AppDimens.smallGap),
                    UiStatusPill(label: status, tone: statusTone),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
