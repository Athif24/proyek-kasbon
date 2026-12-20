import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_tokens.dart';

/// Keadaan kosong sesuai mockup: lingkaran 96, judul, deskripsi, tombol.
class UiEmptyState extends StatelessWidget {
  const UiEmptyState({
    super.key,
    required this.title,
    this.description,
    this.icon = Icons.inbox_outlined,
    this.action,
  });

  final String title;
  final String? description;
  final IconData icon;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppDimens.screenPadding),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              width: AppDimens.emptyCircle,
              height: AppDimens.emptyCircle,
              decoration: const BoxDecoration(
                color: AppColors.avatar1Bg,
                shape: BoxShape.circle,
              ),
              child: Icon(
                icon,
                size: AppDimens.emptyIcon,
                color: AppColors.arang,
              ),
            ),
            const SizedBox(height: AppDimens.cardGap),
            Text(
              title,
              style: AppTypography.emptyTitle,
              textAlign: TextAlign.center,
            ),
            if (description != null) ...[
              const SizedBox(height: AppDimens.mediumGap),
              Text(
                description!,
                style: AppTypography.secondary,
                textAlign: TextAlign.center,
              ),
            ],
            if (action != null) ...[
              const SizedBox(height: AppDimens.cardGap),
              action!,
            ],
          ],
        ),
      ),
    );
  }
}
