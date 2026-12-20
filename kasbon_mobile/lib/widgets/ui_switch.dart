import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_tokens.dart';

/// Saklar kustom 46 x 28 dengan kenop putih 22.
class UiSwitch extends StatelessWidget {
  const UiSwitch({
    super.key,
    required this.value,
    required this.onChanged,
    this.label = 'Saklar',
  });

  final bool value;
  final ValueChanged<bool> onChanged;
  final String label;

  @override
  Widget build(BuildContext context) {
    final aktif = value;
    return MergeSemantics(
      child: Semantics(
        checked: aktif,
        label: label,
        child: GestureDetector(
          onTap: () => onChanged(!aktif),
          child: Container(
            width: AppDimens.switchWidth,
            height: AppDimens.switchHeight,
            padding: EdgeInsets.symmetric(
              horizontal: (AppDimens.switchHeight - AppDimens.switchKnob) / 2,
            ),
            decoration: BoxDecoration(
              color: aktif ? AppColors.piutang : AppColors.saklarMati,
              borderRadius: BorderRadius.circular(AppDimens.pillRadius),
            ),
            alignment: aktif ? Alignment.centerRight : Alignment.centerLeft,
            child: Container(
              width: AppDimens.switchKnob,
              height: AppDimens.switchKnob,
              decoration: const BoxDecoration(
                color: AppColors.putih,
                shape: BoxShape.circle,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
