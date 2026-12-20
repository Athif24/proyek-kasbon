import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_tokens.dart';

/// Chip filter/pengingat kustom, bukan ChoiceChip bawaan.
class UiFilterChip extends StatelessWidget {
  const UiFilterChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onSelected,
  });

  final String label;
  final bool selected;
  final ValueChanged<bool> onSelected;

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: Semantics(
        button: true,
        selected: selected,
        label: label,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(AppDimens.pillRadius),
            onTap: () => onSelected(!selected),
            child: Container(
              constraints: const BoxConstraints(minHeight: AppDimens.touchTarget),
              padding: const EdgeInsets.symmetric(
                horizontal: AppDimens.filterChipPaddingHorizontal,
                vertical: 8,
              ),
              decoration: BoxDecoration(
                color: selected ? AppColors.emas : AppColors.putih,
                borderRadius: BorderRadius.circular(AppDimens.pillRadius),
                border: selected
                    ? null
                    : Border.all(
                        color: AppColors.garis,
                        width: AppDimens.borderWidth,
                      ),
              ),
              child: Center(
                widthFactor: 1,
                child: Text(
                  label,
                  style: AppTypography.secondary.copyWith(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: selected ? AppColors.arang : AppColors.teksSekunder,
                  ),
                  maxLines: 1,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
