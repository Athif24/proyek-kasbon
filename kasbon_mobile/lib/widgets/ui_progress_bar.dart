import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_tokens.dart';

/// Bar progres kustom, bukan LinearProgressIndicator bawaan.
class UiProgressBar extends StatelessWidget {
  const UiProgressBar({
    super.key,
    required this.value,
    required this.color,
    this.trackColor = AppColors.trek,
    this.semanticLabel,
  });

  final double value;
  final Color color;
  final Color trackColor;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: semanticLabel,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final lebar = constraints.maxWidth;
          final terisi = lebar * value.clamp(0.0, 1.0).toDouble();
          return Container(
            height: AppDimens.progressHeight,
            decoration: BoxDecoration(
              color: trackColor,
              borderRadius: BorderRadius.circular(AppDimens.pillRadius),
            ),
            child: Align(
              alignment: Alignment.centerLeft,
              child: SizedBox(
                width: terisi,
                child: Container(
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(AppDimens.pillRadius),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
