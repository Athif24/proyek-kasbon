import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/database_provider.dart'
    show databaseChangeTickProvider, databaseProvider;
import '../../../core/utils/date_utils.dart';
import '../../../core/utils/stats_utils.dart';
import '../../../models/debt_with_payments.dart';
import '../../debts/data/debt_repository.dart';
import '../../debts/data/payment_repository.dart';

final statsPeriodProvider = StateProvider<StatsPeriod>((ref) => StatsPeriod.minggu);

class StatsData {
  const StatsData({
    required this.items,
    required this.range,
    required this.pembayaran,
    required this.sisa,
    required this.tepatWaktu,
    required this.palingLama,
  });

  final List<DebtWithPayments> items;
  final StatsRange range;
  final PaymentTotals pembayaran;
  final OutstandingTotals sisa;
  final TepatWaktuSummary tepatWaktu;
  final List<DebtWithPayments> palingLama;
}

/// Memuat seluruh catatan aktif lalu menghitung ringkasan memakai fungsi murni
/// StatsUtils. Tidak ada logika bisnis di widget.
final statsProvider = FutureProvider<StatsData>((ref) async {
  ref.watch(databaseChangeTickProvider);
  final period = ref.watch(statsPeriodProvider);
  final db = ref.watch(databaseProvider);
  final repository = DebtRepository(db, PaymentRepository(db));
  final items = await repository.getAllActive();
  final range = StatsUtils.range(period, DateUtilsApp.todayJakarta());
  return StatsData(
    items: items,
    range: range,
    pembayaran: StatsUtils.hitungPembayaran(items, range),
    sisa: StatsUtils.hitungSisa(items),
    tepatWaktu: StatsUtils.hitungTepatWaktu(items, range),
    palingLama: StatsUtils.palingLamaBelumLunas(items),
  );
});
