import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_tokens.dart';

/// Tombol bulat putih 44 px untuk header (lonceng, cari, kembali, tutup).
class UiRoundButton extends StatelessWidget {
  const UiRoundButton({
    super.key,
    required this.icon,
    required this.semanticLabel,
    required this.onPressed,
  });

  final IconData icon;
  final String semanticLabel;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: Semantics(
        container: true,
        button: true,
        label: semanticLabel,
        child: Material(
          color: AppColors.putih,
          shape: const CircleBorder(),
          elevation: 0,
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onPressed,
            child: Container(
              width: AppDimens.roundButtonSize,
              height: AppDimens.roundButtonSize,
              decoration: BoxDecoration(
                color: AppColors.putih,
                shape: BoxShape.circle,
                boxShadow: AppShadows.roundButton,
              ),
              child: Icon(
                icon,
                size: AppDimens.roundIconSize,
                color: AppColors.arang,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
