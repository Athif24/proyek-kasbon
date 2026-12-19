import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/money_utils.dart';
import '../../../models/home_summary.dart';

class NetBalanceCard extends StatelessWidget {
  const NetBalanceCard({super.key, required this.summary});

  final HomeSummary summary;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: AppColors.arang,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Saldo bersih',
              style: AppTextStyles.label.copyWith(color: AppColors.abuMuda),
            ),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                MoneyUtils.formatRupiah(summary.saldoBersih),
                style: AppTextStyles.displayAmount.copyWith(
                  color: AppColors.emas,
                  fontSize: 30,
                ),
                maxLines: 1,
              ),
            ),
            const SizedBox(height: 16),
            const Divider(color: AppColors.abuTeks),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _Rincian(
                    label: 'Piutang',
                    nominal: summary.totalPiutang,
                    warna: AppColors.piutang,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _Rincian(
                    label: 'Hutang saya',
                    nominal: summary.totalHutang,
                    warna: AppColors.hutang,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Rincian extends StatelessWidget {
  const _Rincian({
    required this.label,
    required this.nominal,
    required this.warna,
  });

  final String label;
  final int nominal;
  final Color warna;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: AppTextStyles.label.copyWith(color: AppColors.abuMuda),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 4),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            MoneyUtils.formatRupiah(nominal),
            style: AppTextStyles.displayAmount.copyWith(
              color: warna,
              fontSize: 18,
            ),
            maxLines: 1,
          ),
        ),
      ],
    );
  }
}
