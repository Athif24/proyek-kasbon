import 'package:flutter/material.dart';

import '../core/theme/app_tokens.dart';

/// Header layar kustom, bukan AppBar bawaan.
class ScreenHeader extends StatelessWidget {
  const ScreenHeader({
    super.key,
    required this.title,
    this.leading,
    this.action,
    this.titleStyle,
    this.overflow = TextOverflow.ellipsis,
    this.maxLines = 1,
  });

  final String title;
  final Widget? leading;
  final Widget? action;
  final TextStyle? titleStyle;
  final TextOverflow overflow;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppDimens.screenPadding,
        AppDimens.headerTop,
        AppDimens.screenPadding,
        AppDimens.mediumGap,
      ),
      child: Row(
        children: [
          if (leading != null) ...[
            leading!,
            const SizedBox(width: AppDimens.mediumGap),
          ],
          Expanded(
            child: Text(
              title,
              style: titleStyle ?? AppTypography.screenTitle,
              maxLines: maxLines,
              overflow: overflow,
            ),
          ),
          if (action != null) ...[
            const SizedBox(width: AppDimens.mediumGap),
            action!,
          ],
        ],
      ),
    );
  }
}
