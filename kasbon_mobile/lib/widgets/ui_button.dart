import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_tokens.dart';

enum UiButtonVariant { primary, secondary, danger, dark }

/// Tombol kustom: utama arang, sekunder garis arang, bahaya merah.
class UiButton extends StatelessWidget {
  const UiButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = UiButtonVariant.primary,
    this.isLoading = false,
    this.fullWidth = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final UiButtonVariant variant;
  final bool isLoading;
  final bool fullWidth;

  @override
  Widget build(BuildContext context) {
    final warnaLatar = switch (variant) {
      UiButtonVariant.primary => AppColors.arang,
      UiButtonVariant.secondary => Colors.transparent,
      UiButtonVariant.danger => AppColors.hutang,
      UiButtonVariant.dark => AppColors.arang,
    };
    final warnaTeks = switch (variant) {
      UiButtonVariant.secondary => AppColors.arang,
      _ => AppColors.putih,
    };

    final isi = isLoading
        ? SizedBox(
            width: AppDimens.roundIconSize,
            height: AppDimens.roundIconSize,
            child: CircularProgressIndicator(
              strokeWidth: AppDimens.borderWidth,
              color: warnaTeks,
            ),
          )
        : Text(
            label,
            style: AppTypography.button.copyWith(color: warnaTeks),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          );

    final tombol = MergeSemantics(
      child: Semantics(
        button: true,
        label: label,
        child: Material(
          color: warnaLatar,
          borderRadius: BorderRadius.circular(AppDimens.buttonRadius),
          elevation: 0,
          child: InkWell(
            borderRadius: BorderRadius.circular(AppDimens.buttonRadius),
            onTap: isLoading ? null : onPressed,
            child: Container(
              height: AppDimens.buttonHeight,
              padding: const EdgeInsets.symmetric(
                horizontal: AppDimens.cardPadding,
              ),
              alignment: Alignment.center,
              decoration: variant == UiButtonVariant.secondary ||
                      variant == UiButtonVariant.dark
                  ? BoxDecoration(
                      borderRadius: BorderRadius.circular(AppDimens.buttonRadius),
                      border: Border.all(
                        color: variant == UiButtonVariant.dark
                            ? AppColors.teksAtasGelapSekunder
                            : AppColors.arang,
                        width: AppDimens.strongBorderWidth,
                      ),
                    )
                  : null,
              child: isi,
            ),
          ),
        ),
      ),
    );

    if (!fullWidth) return tombol;
    return SizedBox(
      width: double.infinity,
      height: AppDimens.buttonHeight,
      child: tombol,
    );
  }
}
