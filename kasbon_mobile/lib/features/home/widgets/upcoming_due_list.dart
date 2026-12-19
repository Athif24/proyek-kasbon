import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/utils/money_utils.dart';
import '../../../models/debt_with_payments.dart';
import '../../../routes/route_names.dart';
import '../../../widgets/empty_state.dart';

class UpcomingDueList extends StatelessWidget {
  const UpcomingDueList({super.key, required this.items});

  final List<DebtWithPayments> items;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return const EmptyState(message: 'Tidak ada catatan yang perlu diingatkan');
    }

    return Column(
      children: [
        for (final item in items)
          ListTile(
            contentPadding: EdgeInsets.zero,
            onTap: () => context.pushNamed(
              RouteNames.debtDetail,
              pathParameters: {'id': item.debt.id},
            ),
            title: Text(item.debt.nama, style: AppTextStyles.bodyMedium),
            subtitle: Text(
              '${item.status.label} • '
              '${DateUtilsApp.formatIsoDateDisplay(item.debt.jatuhTempo)}',
              style: AppTextStyles.caption,
            ),
            trailing: Text(
              MoneyUtils.formatRupiah(item.sisa),
              style: AppTextStyles.bodyMedium,
            ),
          ),
      ],
    );
  }
}
