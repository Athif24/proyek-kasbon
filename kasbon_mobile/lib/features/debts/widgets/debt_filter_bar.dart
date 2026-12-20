import 'package:flutter/material.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../models/enums/debt_filter.dart';
import '../../../widgets/ui_filter_chip.dart';

class DebtFilterBar extends StatelessWidget {
  const DebtFilterBar({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  final DebtFilter selected;
  final ValueChanged<DebtFilter> onChanged;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final filters = DebtFilter.values;
        final jumlah = filters.length;
        final lebarMaks = (constraints.maxWidth -
                AppDimens.mediumGap * (jumlah - 1)) /
            jumlah;
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final entry in filters.asMap().entries) ...[
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: lebarMaks),
                child: UiFilterChip(
                  key: Key('debt-filter-${entry.value.name}'),
                  label: entry.value.label,
                  selected: entry.value == selected,
                  onSelected: (_) => onChanged(entry.value),
                ),
              ),
              if (entry.key < jumlah - 1)
                const SizedBox(width: AppDimens.mediumGap),
            ],
          ],
        );
      },
    );
  }
}
