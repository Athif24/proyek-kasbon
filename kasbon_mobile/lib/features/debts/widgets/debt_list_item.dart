import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/utils/money_utils.dart';
import '../../../models/debt_with_payments.dart';
import '../../../models/enums/debt_direction.dart';
import '../../../models/enums/debt_status.dart';
import '../../../routes/route_names.dart';
import '../../../widgets/ui_list_row.dart';
import '../../../widgets/ui_status_pill.dart';

class DebtListItem extends StatelessWidget {
  const DebtListItem({super.key, required this.item});

  final DebtWithPayments item;

  Color get _warnaArah => item.debt.arah == DebtDirection.piutang
      ? AppColors.piutang
      : AppColors.hutang;

  UiPillTone get _toneStatus => switch (item.status) {
        DebtStatus.terlambat => UiPillTone.terlambat,
        DebtStatus.aktif || DebtStatus.lunas => UiPillTone.aktif,
      };

  String get _sekunder {
    final tanggal = DateUtilsApp.formatIsoDateShort(item.debt.jatuhTempo);
    if (item.status == DebtStatus.lunas) return tanggal;
    final bayar = item.totalBayar <= 0
        ? 'belum dibayar'
        : '${(item.progres * 100).round()}% terbayar';
    return '$tanggal · $bayar';
  }

  @override
  Widget build(BuildContext context) {
    return UiListRow(
      nama: item.debt.nama,
      sekunder: _sekunder,
      nominal: MoneyUtils.formatRupiah(item.sisa),
      nominalColor: _warnaArah,
      status: item.status.label,
      statusTone: _toneStatus,
      progres: item.progres,
      progresColor: _warnaArah,
      onTap: () => context.pushNamed(
        RouteNames.debtDetail,
        pathParameters: {'id': item.debt.id},
      ),
    );
  }
}
