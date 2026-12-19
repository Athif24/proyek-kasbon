import '../../models/debt_with_payments.dart';
import '../../models/enums/debt_direction.dart';
import '../../models/enums/debt_status.dart';
import '../../models/payment.dart';
import 'date_utils.dart';

/// Periode statistik. Semua batas dihitung di zona Asia/Jakarta.
enum StatsPeriod { minggu, bulan, tahun }

class StatsRange {
  const StatsRange({required this.start, required this.endExclusive});

  /// Awal periode (inklusif), jam 00:00.
  final DateTime start;

  /// Batas akhir (eksklusif), jam 00:00 hari berikutnya/bulan berikutnya/dst.
  final DateTime endExclusive;

  bool contains(DateTime date) {
    final day = DateTime(date.year, date.month, date.day);
    return !day.isBefore(start) && day.isBefore(endExclusive);
  }
}

class PaymentTotals {
  const PaymentTotals({required this.diterima, required this.dibayar});

  /// Total pembayaran pada catatan Piutang.
  final int diterima;

  /// Total pembayaran pada catatan Hutang saya.
  final int dibayar;
}

class OutstandingTotals {
  const OutstandingTotals({required this.piutang, required this.hutang});

  final int piutang;
  final int hutang;

  int get total => piutang + hutang;
}

class TepatWaktuSummary {
  const TepatWaktuSummary({
    required this.tepatWaktu,
    required this.totalLunas,
  });

  final int tepatWaktu;
  final int totalLunas;
}

/// Semua hitungan statistik berupa fungsi murni, bebas dari widget dan DB.
class StatsUtils {
  StatsUtils._();

  /// [today] sudah berupa tanggal di Asia/Jakarta (jam 00:00).
  static StatsRange range(StatsPeriod period, DateTime today) {
    final day = DateTime(today.year, today.month, today.day);
    switch (period) {
      case StatsPeriod.minggu:
        // Senin = weekday 1, Minggu = 7.
        final start = day.subtract(Duration(days: day.weekday - 1));
        return StatsRange(
          start: start,
          endExclusive: start.add(const Duration(days: 7)),
        );
      case StatsPeriod.bulan:
        final start = DateTime(day.year, day.month);
        return StatsRange(
          start: start,
          endExclusive: DateTime(day.year, day.month + 1),
        );
      case StatsPeriod.tahun:
        final start = DateTime(day.year);
        return StatsRange(
          start: start,
          endExclusive: DateTime(day.year + 1),
        );
    }
  }

  /// Diterima/Dibayar dari pembayaran aktif (soft delete diabaikan),
  /// berdasarkan tanggal bayar dan arah catatan induknya.
  static PaymentTotals hitungPembayaran(
    List<DebtWithPayments> items,
    StatsRange range,
  ) {
    var diterima = 0;
    var dibayar = 0;
    for (final item in items) {
      if (item.debt.deletedAt != null) continue;
      for (final payment in item.payments) {
        if (payment.deletedAt != null) continue;
        final tanggal = DateUtilsApp.parseIsoDate(payment.tanggal);
        if (!range.contains(tanggal)) continue;
        if (item.debt.arah == DebtDirection.piutang) {
          diterima += payment.nominal;
        } else {
          dibayar += payment.nominal;
        }
      }
    }
    return PaymentTotals(diterima: diterima, dibayar: dibayar);
  }

  /// Sisa saat ini per arah. Catatan soft delete tidak dihitung.
  static OutstandingTotals hitungSisa(List<DebtWithPayments> items) {
    var piutang = 0;
    var hutang = 0;
    for (final item in items) {
      if (item.debt.deletedAt != null) continue;
      if (item.debt.arah == DebtDirection.piutang) {
        piutang += item.sisa;
      } else {
        hutang += item.sisa;
      }
    }
    return OutstandingTotals(piutang: piutang, hutang: hutang);
  }

  /// Catatan yang menjadi lunas pada periode ini: pembayaran aktif terakhir
  /// jatuh di periode dan sisa == 0. Tepat waktu jika tanggal bayar terakhir
  /// tidak melebihi jatuh tempo.
  static TepatWaktuSummary hitungTepatWaktu(
    List<DebtWithPayments> items,
    StatsRange range,
  ) {
    var tepat = 0;
    var lunas = 0;
    for (final item in items) {
      if (item.debt.deletedAt != null) continue;
      if (item.status != DebtStatus.lunas) continue;

      Payment? terakhir;
      for (final payment in item.payments) {
        if (payment.deletedAt != null) continue;
        if (terakhir == null ||
            payment.tanggal.compareTo(terakhir.tanggal) > 0) {
          terakhir = payment;
        }
      }
      if (terakhir == null) continue;
      final tanggalBayar = DateUtilsApp.parseIsoDate(terakhir.tanggal);
      if (!range.contains(tanggalBayar)) continue;

      lunas++;
      final jatuhTempo = DateUtilsApp.parseIsoDate(item.debt.jatuhTempo);
      if (!tanggalBayar.isAfter(jatuhTempo)) tepat++;
    }
    return TepatWaktuSummary(tepatWaktu: tepat, totalLunas: lunas);
  }

  /// Maksimal [limit] catatan dengan sisa > 0, diurutkan dari tanggal pinjam
  /// paling lama. Catatan soft delete diabaikan.
  static List<DebtWithPayments> palingLamaBelumLunas(
    List<DebtWithPayments> items, {
    int limit = 3,
  }) {
    final result = items
        .where((item) => item.debt.deletedAt == null && item.sisa > 0)
        .toList();
    result.sort((a, b) {
      final compare = a.debt.tanggalPinjam.compareTo(b.debt.tanggalPinjam);
      if (compare != 0) return compare;
      return a.debt.id.compareTo(b.debt.id);
    });
    if (result.length <= limit) return result;
    return result.sublist(0, limit);
  }
}
