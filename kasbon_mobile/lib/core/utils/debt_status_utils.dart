import '../../models/enums/debt_status.dart';
import 'date_utils.dart';

class DebtStatusUtils {
  DebtStatusUtils._();

  /// Hitung sisa = nominal_total - total_bayar, tidak pernah negatif.
  static int hitungSisa({
    required int nominalTotal,
    required int totalBayar,
  }) {
    final sisa = nominalTotal - totalBayar;
    return sisa < 0 ? 0 : sisa;
  }

  /// Tentukan status hutang.
  /// Aturan (sesuai instruksi Tahap 1):
  /// - Lunas: sisa == 0
  /// - Terlambat: sisa > 0 dan tanggal hari ini (Asia/Jakarta) > jatuh_tempo
  /// - Aktif: selain itu (termasuk jatuh tempo hari ini)
  static DebtStatus hitungStatus({
    required int sisa,
    required DateTime jatuhTempo,
    DateTime? today,
  }) {
    if (sisa <= 0) {
      return DebtStatus.lunas;
    }

    final todayDate = _dateOnly(today ?? DateUtilsApp.todayJakarta());
    final dueDate = _dateOnly(jatuhTempo);

    if (todayDate.isAfter(dueDate)) {
      return DebtStatus.terlambat;
    }

    return DebtStatus.aktif;
  }

  static DebtStatus hitungStatusDariIso({
    required int sisa,
    required String jatuhTempoIso,
    DateTime? today,
  }) {
    return hitungStatus(
      sisa: sisa,
      jatuhTempo: DateUtilsApp.parseIsoDate(jatuhTempoIso),
      today: today,
    );
  }

  static DateTime _dateOnly(DateTime date) {
    return DateTime(date.year, date.month, date.day);
  }
}
