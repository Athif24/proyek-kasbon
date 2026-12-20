import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/money_utils.dart';
import '../../../models/home_summary.dart';
import '../../../widgets/ui_hero_card.dart';

class NetBalanceCard extends StatelessWidget {
  const NetBalanceCard({super.key, required this.summary});

  final HomeSummary summary;

  @override
  Widget build(BuildContext context) {
    return UiHeroCard(
      label: 'Saldo bersih',
      amount: MoneyUtils.formatRupiah(summary.saldoBersih),
      pieces: [
        HeroPiece(
          label: 'Piutang',
          amount: MoneyUtils.formatRupiah(summary.totalPiutang),
          dotColor: AppColors.emas,
        ),
        HeroPiece(
          label: 'Hutang saya',
          amount: MoneyUtils.formatRupiah(summary.totalHutang),
          dotColor: AppColors.titikHutang,
        ),
      ],
    );
  }
}
