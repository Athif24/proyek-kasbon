import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_tokens.dart';

class HeroPiece {
  const HeroPiece({
    required this.label,
    required this.amount,
    required this.dotColor,
  });

  final String label;
  final String amount;
  final Color dotColor;
}

/// Kartu gelap (hero) dengan angka besar dan dua ubin rincian.
class UiHeroCard extends StatelessWidget {
  const UiHeroCard({
    super.key,
    required this.label,
    required this.amount,
    required this.pieces,
  });

  final String label;
  final String amount;
  final List<HeroPiece> pieces;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(
        horizontal: AppDimens.screenPadding,
        vertical: AppDimens.heroMarginVertical,
      ),
      padding: const EdgeInsets.all(AppDimens.heroPadding),
      decoration: BoxDecoration(
        color: AppColors.arang,
        borderRadius: BorderRadius.circular(AppDimens.heroRadius),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: AppTypography.heroLabel),
          const SizedBox(height: AppDimens.heroLabelGap),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(amount, style: AppTypography.heroAmount, maxLines: 1),
          ),
          const SizedBox(height: AppDimens.heroAmountGap),
          Row(
            children: [
              for (var i = 0; i < pieces.length; i++) ...[
                if (i > 0) const SizedBox(width: AppDimens.heroTileGap),
                Expanded(child: _Tile(piece: pieces[i])),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({required this.piece});

  final HeroPiece piece;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppDimens.heroTilePadding),
      decoration: BoxDecoration(
        color: AppColors.putih.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(AppDimens.heroTileRadius),
      ),
      child: Row(
        children: [
          Container(
            width: AppDimens.heroDotSize,
            height: AppDimens.heroDotSize,
            decoration: BoxDecoration(
              color: piece.dotColor,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: AppDimens.mediumGap),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  piece.label,
                  style: AppTypography.heroLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: AppDimens.heroLabelGap),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    piece.amount,
                    style: AppTypography.heroAmountSmall,
                    maxLines: 1,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
