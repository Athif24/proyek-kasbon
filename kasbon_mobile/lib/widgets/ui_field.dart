import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_tokens.dart';

/// Field dengan label di atas, tinggi 48, radius 14, tanpa garis batas.
class UiField extends StatelessWidget {
  const UiField({
    super.key,
    this.label,
    this.hint,
    this.controller,
    this.focusNode,
    this.onChanged,
    this.keyboardType,
    this.textInputAction,
    this.obscureText = false,
    this.prefixIcon,
    this.suffixIcon,
    this.fillColor,
  });

  final String? label;
  final String? hint;
  final TextEditingController? controller;
  final FocusNode? focusNode;
  final ValueChanged<String>? onChanged;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final bool obscureText;
  final Widget? prefixIcon;
  final Widget? suffixIcon;
  final Color? fillColor;

  @override
  Widget build(BuildContext context) {
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppDimens.inputRadius),
      borderSide: BorderSide.none,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (label != null) ...[
          Text(label!, style: AppTypography.fieldLabel),
          const SizedBox(height: AppDimens.tinyGap),
        ],
        SizedBox(
          height: AppDimens.fieldHeight,
          child: TextField(
            controller: controller,
            focusNode: focusNode,
            onChanged: onChanged,
            keyboardType: keyboardType,
            textInputAction: textInputAction,
            obscureText: obscureText,
            style: AppTypography.fieldContent,
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: AppTypography.secondary,
              filled: true,
              fillColor: fillColor ?? AppColors.putih,
              border: border,
              enabledBorder: border,
              focusedBorder: border,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: AppDimens.fieldPaddingHorizontal,
              ),
              isDense: true,
              prefixIcon: prefixIcon,
              suffixIcon: suffixIcon,
            ),
          ),
        ),
      ],
    );
  }
}
