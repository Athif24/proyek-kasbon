import 'package:flutter/material.dart';

import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/utils/money_utils.dart';
import '../../../models/payment.dart';

class PaymentHistoryList extends StatelessWidget {
  const PaymentHistoryList({super.key, required this.payments});

  final List<Payment> payments;

  @override
  Widget build(BuildContext context) {
    if (payments.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Text('Belum ada pembayaran', style: AppTextStyles.caption),
      );
    }

    return Column(
      children: [
        for (final payment in payments)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.payments_outlined),
            title: Text(
              MoneyUtils.formatRupiah(payment.nominal),
              style: AppTextStyles.bodyMedium,
            ),
            subtitle: Text(
              DateUtilsApp.formatIsoDateDisplay(payment.tanggal),
              style: AppTextStyles.caption,
            ),
          ),
      ],
    );
  }
}
