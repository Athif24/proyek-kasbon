import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_tokens.dart';

/// Segmented control kustom: latar abu, item aktif arang, bukan TabBar bawaan.
class UiSegmentedControl extends StatelessWidget {
  const UiSegmentedControl({
    super.key,
    required this.labels,
    required this.selectedIndex,
    required this.onChanged,
    this.itemKeys,
  });

  final List<String> labels;
  final int selectedIndex;
  final ValueChanged<int> onChanged;

  /// Key opsional per item, dipakai layar yang key periodenya harus bertahan.
  final List<Key?>? itemKeys;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppDimens.segmentPadding),
      decoration: BoxDecoration(
        color: AppColors.trek,
        borderRadius: BorderRadius.circular(AppDimens.segmentOuterRadius),
      ),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++) ...[
            if (i > 0) const SizedBox(width: AppDimens.segmentGap),
            Expanded(
              child: _Item(
                key: itemKeys != null && i < itemKeys!.length
                    ? itemKeys![i]
                    : null,
                label: labels[i],
                selected: i == selectedIndex,
                onTap: () => onChanged(i),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Item extends StatelessWidget {
  const _Item({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: Semantics(
        button: true,
        selected: selected,
        label: label,
        child: SizedBox(
          height: AppDimens.segmentItemHeight,
          child: Material(
            color: selected ? AppColors.arang : Colors.transparent,
            borderRadius: BorderRadius.circular(AppDimens.segmentInnerRadius),
            child: InkWell(
              borderRadius: BorderRadius.circular(AppDimens.segmentInnerRadius),
              onTap: onTap,
              child: Center(
                child: Text(
                  label,
                  style: AppTypography.navActive.copyWith(
                    color: selected
                        ? AppColors.putih
                        : AppColors.pillNetralTeks,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
