import 'package:flutter/material.dart';

import '../../../models/enums/debt_filter.dart';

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
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final filter in DebtFilter.values)
          SizedBox(
            height: 44,
            child: ChoiceChip(
              label: Text(filter.label),
              selected: filter == selected,
              onSelected: (_) => onChanged(filter),
            ),
          ),
      ],
    );
  }
}
