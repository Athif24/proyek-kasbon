import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/utils/money_utils.dart';
import '../../../models/debt_with_payments.dart';
import '../../../models/enums/debt_direction.dart';
import '../../../models/enums/debt_status.dart';
import '../../../routes/route_names.dart';
import '../../../widgets/app_card.dart';

class DebtListItem extends StatelessWidget {
  const DebtListItem({super.key, required this.item});

  final DebtWithPayments item;

  Color get _warnaArah => item.debt.arah == DebtDirection.piutang
      ? AppColors.piutang
      : AppColors.hutang;

  Color get _warnaStatus {
    switch (item.status) {
      case DebtStatus.lunas:
        return AppColors.piutang;
      case DebtStatus.terlambat:
        return AppColors.hutang;
      case DebtStatus.aktif:
        return AppColors.arang;
    }
  }

  static String _inisial(String nama) {
    final kata = nama.trim().split(RegExp(r'\s+')).where((s) => s.isNotEmpty);
    if (kata.isEmpty) return '?';
    return kata.take(2).map((s) => s[0].toUpperCase()).join();
  }

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: () => context.pushNamed(
        RouteNames.debtDetail,
        pathParameters: {'id': item.debt.id},
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                backgroundColor: _warnaArah.withValues(alpha: 0.15),
                child: Text(
                  _inisial(item.debt.nama),
                  style: AppTextStyles.bodyMedium.copyWith(color: _warnaArah),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.debt.nama,
                      style: AppTextStyles.bodyMedium,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      'Jatuh tempo ${DateUtilsApp.formatIsoDateDisplay(item.debt.jatuhTempo)}',
                      style: AppTextStyles.caption,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      MoneyUtils.formatRupiah(item.sisa),
                      style: AppTextStyles.displayAmount.copyWith(
                        color: _warnaArah,
                        fontSize: 16,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Container(
                      padding:
                          const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: _warnaStatus,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        item.status.label,
                        style: AppTextStyles.caption.copyWith(
                          color: AppColors.putih,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          LinearProgressIndicator(
            value: item.progres,
            minHeight: 4,
            backgroundColor: AppColors.abuMuda,
            color: _warnaArah,
          ),
        ],
      ),
    );
  }
}
