import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/utils/money_utils.dart';
import '../../../models/debt_with_payments.dart';
import '../../../models/enums/debt_direction.dart';
import '../../../models/enums/debt_status.dart';
import '../../../routes/route_names.dart';
import '../../../widgets/ui_empty_state.dart';
import '../../../widgets/ui_list_row.dart';
import '../../../widgets/ui_status_pill.dart';

class UpcomingDueList extends StatelessWidget {
  const UpcomingDueList({super.key, required this.items});

  final List<DebtWithPayments> items;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return const UiEmptyState(
        title: 'Belum ada jatuh tempo',
        description: 'Catatan yang mendekat jatuh temponya akan tampil di sini.',
        icon: Icons.notifications_none,
      );
    }

    return Column(
      children: [
        for (final item in items)
          Padding(
            padding: const EdgeInsets.only(bottom: AppDimens.rowSpacing),
            child: UiListRow(
              nama: item.debt.nama,
              sekunder:
                  '${item.status.label} • '
                  '${DateUtilsApp.formatIsoDateDisplay(item.debt.jatuhTempo)}',
              nominal: MoneyUtils.formatRupiah(item.sisa),
              nominalColor: item.debt.arah == DebtDirection.piutang
                  ? AppColors.piutang
                  : AppColors.hutang,
              status: item.status.label,
              statusTone: _tone(item.status),
              onTap: () => context.pushNamed(
                RouteNames.debtDetail,
                pathParameters: {'id': item.debt.id},
              ),
            ),
          ),
      ],
    );
  }

  UiPillTone _tone(DebtStatus status) => switch (status) {
        DebtStatus.terlambat => UiPillTone.terlambat,
        DebtStatus.aktif || DebtStatus.lunas => UiPillTone.aktif,
      };
}
