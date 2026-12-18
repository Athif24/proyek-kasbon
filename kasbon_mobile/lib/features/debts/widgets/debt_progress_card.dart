import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/utils/money_utils.dart';
import '../../../models/debt_with_payments.dart';
import '../../../models/enums/debt_direction.dart';
import '../../../widgets/app_card.dart';

class DebtProgressCard extends StatelessWidget {
  const DebtProgressCard({super.key, required this.item});

  final DebtWithPayments item;

  @override
  Widget build(BuildContext context) {
    final warna = item.debt.arah == DebtDirection.piutang
        ? AppColors.piutang
        : AppColors.hutang;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Sisa', style: AppTextStyles.label),
          const SizedBox(height: 4),
          Text(
            MoneyUtils.formatRupiah(item.sisa),
            style: AppTextStyles.heading.copyWith(color: warna, fontSize: 28),
          ),
          const SizedBox(height: 4),
          Text(
            'Total ${MoneyUtils.formatRupiah(item.debt.nominalTotal)} • '
            'Sudah dibayar ${MoneyUtils.formatRupiah(item.totalBayar)}',
            style: AppTextStyles.caption,
          ),
          const SizedBox(height: 16),
          LinearProgressIndicator(
            value: item.progres,
            minHeight: 8,
            backgroundColor: AppColors.abuMuda,
            color: warna,
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Jatuh tempo ${DateUtilsApp.formatIsoDateDisplay(item.debt.jatuhTempo)}',
                style: AppTextStyles.body,
              ),
              Text(item.status.label, style: AppTextStyles.bodyMedium),
            ],
          ),
        ],
      ),
    );
  }
}
