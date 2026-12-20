import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../core/database/app_database.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/utils/debt_status_utils.dart';
import '../../../core/utils/phone_utils.dart';
import '../../../models/debt.dart';
import '../../../models/debt_input.dart';
import '../../../models/debt_with_payments.dart';
import '../../../models/enums/debt_direction.dart';
import '../../../models/enums/debt_filter.dart';
import '../../../models/enums/debt_status.dart';
import '../../../models/home_summary.dart';
import '../../../models/payment.dart';
import 'payment_repository.dart';

/// Pintu tunggal untuk operasi catatan lokal (hutang saya / piutang).
class DebtRepository {
  DebtRepository(this._db, this._paymentRepository);

  final AppDatabase _db;
  final PaymentRepository _paymentRepository;

  static Debt fromRow(DebtRow row) {
    return Debt(
      id: row.id,
      arah: DebtDirection.fromValue(row.arah),
      nama: row.nama,
      nomorWa: row.nomorWa,
      nominalTotal: row.nominalTotal,
      tanggalPinjam: row.tanggalPinjam,
      jatuhTempo: row.jatuhTempo,
      catatan: row.catatan,
      pengingatH3: row.pengingatH3,
      pengingatH1: row.pengingatH1,
      pengingatH0: row.pengingatH0,
      createdAt: row.createdAt,
      updatedAt: row.updatedAt,
      deletedAt: row.deletedAt,
      isDirty: row.isDirty,
    );
  }

  Future<List<DebtWithPayments>> getDebts({
    required DebtDirection arah,
    required DebtFilter filter,
    DateTime? today,
  }) async {
    final items = await _loadActive(today: today);
    final result = items
        .where((item) => item.debt.arah == arah && filter.matches(item.status))
        .toList();
    result.sort((a, b) => a.debt.jatuhTempo.compareTo(b.debt.jatuhTempo));
    return result;
  }

  /// Yang terlambat didahulukan, lalu yang paling dekat jatuh temponya.
  Future<List<DebtWithPayments>> getUpcomingDue({
    int limit = 5,
    DateTime? today,
  }) async {
    final items = await _loadActive(today: today);
    final result = items.where((item) => item.status != DebtStatus.lunas).toList();
    result.sort((a, b) {
      final aTerlambat = a.status == DebtStatus.terlambat ? 0 : 1;
      final bTerlambat = b.status == DebtStatus.terlambat ? 0 : 1;
      if (aTerlambat != bTerlambat) return aTerlambat.compareTo(bTerlambat);
      return a.debt.jatuhTempo.compareTo(b.debt.jatuhTempo);
    });
    if (result.length <= limit) return result;
    return result.sublist(0, limit);
  }

  Future<HomeSummary> getHomeSummary({DateTime? today}) async {
    final items = await _loadActive(today: today);
    var piutang = 0;
    var hutang = 0;
    for (final item in items) {
      if (item.debt.arah == DebtDirection.piutang) {
        piutang += item.sisa;
      } else {
        hutang += item.sisa;
      }
    }
    return HomeSummary(
      totalPiutang: piutang,
      totalHutang: hutang,
      saldoBersih: piutang - hutang,
    );
  }

  Future<DebtWithPayments?> getById(String id, {DateTime? today}) async {
    final items = await _loadActive(today: today);
    for (final item in items) {
      if (item.debt.id == id) return item;
    }
    return null;
  }

  /// Semua catatan belum dihapus, dipakai untuk menyusun ulang jadwal notifikasi.
  Future<List<DebtWithPayments>> getAllActive({DateTime? today}) {
    return _loadActive(today: today);
  }

  Future<List<Payment>> getPayments(String debtId) {
    return _paymentRepository.getByDebtId(debtId);
  }

  Future<String> addDebt(DebtInput input) async {
    _validasi(input);

    final now = DateTime.now().toUtc().toIso8601String();
    final id = Uuid().v4();
    final nomorWa = input.nomorWa.trim().isEmpty
        ? null
        : PhoneUtils.normalizeTo62(input.nomorWa);
    final catatan = input.catatan.trim().isEmpty ? null : input.catatan.trim();

    await _db.into(_db.debts).insert(
          DebtsCompanion.insert(
            id: id,
            arah: input.arah.value,
            nama: input.nama.trim(),
            nomorWa: Value(nomorWa),
            nominalTotal: input.nominalTotal,
            tanggalPinjam: DateUtilsApp.toIsoDate(input.tanggalPinjam),
            jatuhTempo: DateUtilsApp.toIsoDate(input.jatuhTempo),
            catatan: Value(catatan),
            pengingatH3: Value(input.pengingatH3),
            pengingatH1: Value(input.pengingatH1),
            pengingatH0: Value(input.pengingatH0),
            createdAt: now,
            updatedAt: now,
            isDirty: const Value(true),
          ),
        );
    return id;
  }

  Future<void> updateDebt(String id, DebtInput input) async {
    _validasi(input);

    final now = DateTime.now().toUtc().toIso8601String();
    final nomorWa = input.nomorWa.trim().isEmpty
        ? null
        : PhoneUtils.normalizeTo62(input.nomorWa);
    final catatan = input.catatan.trim().isEmpty ? null : input.catatan.trim();

    await (_db.update(_db.debts)..where((t) => t.id.equals(id))).write(
      DebtsCompanion(
        arah: Value(input.arah.value),
        nama: Value(input.nama.trim()),
        nomorWa: Value(nomorWa),
        nominalTotal: Value(input.nominalTotal),
        tanggalPinjam: Value(DateUtilsApp.toIsoDate(input.tanggalPinjam)),
        jatuhTempo: Value(DateUtilsApp.toIsoDate(input.jatuhTempo)),
        catatan: Value(catatan),
        pengingatH3: Value(input.pengingatH3),
        pengingatH1: Value(input.pengingatH1),
        pengingatH0: Value(input.pengingatH0),
        updatedAt: Value(now),
        isDirty: const Value(true),
      ),
    );
  }

  /// Soft delete catatan dan seluruh pembayarannya dalam satu transaksi.
  Future<void> softDeleteDebt(String id) async {
    final now = DateTime.now().toUtc().toIso8601String();
    await _db.transaction(() async {
      await (_db.update(_db.debts)..where((t) => t.id.equals(id))).write(
        DebtsCompanion(
          deletedAt: Value(now),
          updatedAt: Value(now),
          isDirty: const Value(true),
        ),
      );
      await _paymentRepository.softDeleteByDebtId(id, now);
    });
  }

  /// Tandai lunas = buat pembayaran sebesar sisa pada tanggal hari ini.
  Future<void> markAsPaid(String id, {DateTime? today}) async {
    final item = await getById(id, today: today);
    if (item == null || item.sisa <= 0) return;
    await _paymentRepository.addPayment(
      debtId: id,
      nominal: item.sisa,
      tanggal: _paymentRepository.tanggalHariIniIso(today: today),
    );
  }

  Future<List<DebtWithPayments>> _loadActive({DateTime? today}) async {
    final debtRows = await (_db.select(_db.debts)
          ..where((t) => t.deletedAt.isNull()))
        .get();
    final paymentRows = await (_db.select(_db.payments)
          ..where((t) => t.deletedAt.isNull()))
        .get();

    final paymentsByDebt = <String, List<Payment>>{};
    for (final row in paymentRows) {
      final payment = PaymentRepository.fromRow(row);
      (paymentsByDebt[payment.debtId] ??= []).add(payment);
    }

    final todayDate = today ?? DateUtilsApp.todayJakarta();
    return debtRows.map((row) {
      // Urutan riwayat: tanggal bayar terbaru, lalu waktu dibuat terbaru.
      final payments = List<Payment>.from(
        paymentsByDebt[row.id] ?? const <Payment>[],
      )..sort((a, b) {
        final tanggal = b.tanggal.compareTo(a.tanggal);
        if (tanggal != 0) return tanggal;
        return b.createdAt.compareTo(a.createdAt);
      });
      final totalBayar = payments.fold<int>(0, (sum, p) => sum + p.nominal);
      final sisa = DebtStatusUtils.hitungSisa(
        nominalTotal: row.nominalTotal,
        totalBayar: totalBayar,
      );
      final status = DebtStatusUtils.hitungStatusDariIso(
        sisa: sisa,
        jatuhTempoIso: row.jatuhTempo,
        today: todayDate,
      );
      final progres = row.nominalTotal <= 0
          ? 1.0
          : (totalBayar / row.nominalTotal).clamp(0.0, 1.0).toDouble();
      return DebtWithPayments(
        debt: fromRow(row),
        payments: payments,
        totalBayar: totalBayar,
        sisa: sisa,
        status: status,
        progres: progres,
      );
    }).toList();
  }

  void _validasi(DebtInput input) {
    if (input.nama.trim().isEmpty) {
      throw ArgumentError.value(input.nama, 'nama', 'Nama wajib diisi');
    }
    if (input.nominalTotal <= 0) {
      throw ArgumentError.value(
        input.nominalTotal,
        'nominalTotal',
        'Nominal harus lebih dari 0',
      );
    }
    if (input.jatuhTempo.isBefore(input.tanggalPinjam)) {
      throw ArgumentError.value(
        input.jatuhTempo,
        'jatuhTempo',
        'Jatuh tempo tidak boleh sebelum tanggal pinjam',
      );
    }
  }
}
