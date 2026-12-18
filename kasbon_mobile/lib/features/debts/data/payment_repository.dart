import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../core/database/app_database.dart';
import '../../../core/utils/date_utils.dart';
import '../../../models/payment.dart';

/// Pintu tunggal untuk data pembayaran lokal.
class PaymentRepository {
  PaymentRepository(this._db);

  final AppDatabase _db;

  static Payment fromRow(PaymentRow row) {
    return Payment(
      id: row.id,
      debtId: row.debtId,
      nominal: row.nominal,
      tanggal: row.tanggal,
      createdAt: row.createdAt,
      updatedAt: row.updatedAt,
      deletedAt: row.deletedAt,
      isDirty: row.isDirty,
    );
  }

  Future<List<Payment>> getByDebtId(String debtId) async {
    final rows = await (_db.select(_db.payments)
          ..where((t) => t.debtId.equals(debtId) & t.deletedAt.isNull())
          ..orderBy([
            (t) => OrderingTerm.desc(t.tanggal),
            (t) => OrderingTerm.desc(t.createdAt),
          ]))
        .get();
    return rows.map(fromRow).toList();
  }

  Future<int> totalBayar(String debtId) async {
    final rows = await (_db.select(_db.payments)
          ..where((t) => t.debtId.equals(debtId) & t.deletedAt.isNull()))
        .get();
    return rows.fold<int>(0, (sum, row) => sum + row.nominal);
  }

  Future<String> addPayment({
    required String debtId,
    required int nominal,
    required String tanggal,
  }) async {
    if (nominal <= 0) {
      throw ArgumentError.value(nominal, 'nominal', 'Nominal harus lebih dari 0');
    }

    final debtRow = await (_db.select(_db.debts)
          ..where((t) => t.id.equals(debtId) & t.deletedAt.isNull()))
        .getSingleOrNull();
    if (debtRow == null) {
      throw ArgumentError.value(debtId, 'debtId', 'Catatan tidak ditemukan');
    }

    final sisa = debtRow.nominalTotal - await totalBayar(debtId);
    if (nominal > sisa) {
      throw ArgumentError.value(
        nominal,
        'nominal',
        'Nominal tidak boleh melebihi sisa',
      );
    }

    final now = DateTime.now().toUtc().toIso8601String();
    final id = Uuid().v4();

    await _db.transaction(() async {
      await _db.into(_db.payments).insert(
            PaymentsCompanion.insert(
              id: id,
              debtId: debtId,
              nominal: nominal,
              tanggal: tanggal,
              createdAt: now,
              updatedAt: now,
              isDirty: const Value(true),
            ),
          );
      await _touchDebt(debtId, now);
    });

    return id;
  }

  Future<void> softDeletePayment(String id) async {
    final row = await (_db.select(_db.payments)
          ..where((t) => t.id.equals(id) & t.deletedAt.isNull()))
        .getSingleOrNull();
    if (row == null) return;

    final now = DateTime.now().toUtc().toIso8601String();
    await _db.transaction(() async {
      await (_db.update(_db.payments)..where((t) => t.id.equals(id))).write(
            PaymentsCompanion(
              deletedAt: Value(now),
              updatedAt: Value(now),
              isDirty: const Value(true),
            ),
          );
      await _touchDebt(row.debtId, now);
    });
  }

  /// Dipakai saat catatan induk dihapus: semua pembayarannya ikut soft delete.
  Future<void> softDeleteByDebtId(String debtId, String now) async {
    await (_db.update(_db.payments)
          ..where((t) => t.debtId.equals(debtId) & t.deletedAt.isNull()))
        .write(
          PaymentsCompanion(
            deletedAt: Value(now),
            updatedAt: Value(now),
            isDirty: const Value(true),
          ),
        );
  }

  /// Tanggal pembayaran "hari ini" di Asia/Jakarta, dipakai oleh Tandai lunas.
  String tanggalHariIniIso({DateTime? today}) {
    return DateUtilsApp.toIsoDate(today ?? DateUtilsApp.todayJakarta());
  }

  Future<void> _touchDebt(String debtId, String now) async {
    await (_db.update(_db.debts)..where((t) => t.id.equals(debtId))).write(
      DebtsCompanion(
        updatedAt: Value(now),
        isDirty: const Value(true),
      ),
    );
  }
}
