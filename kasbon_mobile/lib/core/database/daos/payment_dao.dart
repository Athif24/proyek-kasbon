import 'package:drift/drift.dart';

import '../app_database.dart';
import '../tables/payments_table.dart';

part 'payment_dao.g.dart';

@DriftAccessor(tables: [Payments])
class PaymentDao extends DatabaseAccessor<AppDatabase> with _$PaymentDaoMixin {
  PaymentDao(super.db);

  Future<List<PaymentRow>> getByDebtId(String debtId) {
    return (select(payments)
          ..where((t) => t.debtId.equals(debtId) & t.deletedAt.isNull())
          ..orderBy([(t) => OrderingTerm.desc(t.tanggal)]))
        .get();
  }

  Stream<List<PaymentRow>> watchByDebtId(String debtId) {
    return (select(payments)
          ..where((t) => t.debtId.equals(debtId) & t.deletedAt.isNull())
          ..orderBy([(t) => OrderingTerm.desc(t.tanggal)]))
        .watch();
  }

  Future<void> insertPayment(PaymentsCompanion entry) {
    return into(payments).insert(entry);
  }

  Future<void> softDeletePayment(String id, String deletedAtIso) {
    return (update(payments)..where((t) => t.id.equals(id))).write(
      PaymentsCompanion(
        deletedAt: Value(deletedAtIso),
        updatedAt: Value(deletedAtIso),
        isDirty: const Value(true),
      ),
    );
  }

  /// Baris yang perlu diunggah, termasuk tombstone.
  Future<List<PaymentRow>> getDirtyRows() {
    return (select(payments)
          ..where((t) => t.isDirty.equals(true))
          ..orderBy([
            (t) => OrderingTerm.asc(t.createdAt),
            (t) => OrderingTerm.asc(t.id),
          ]))
        .get();
  }

  Future<int> countDirty() async {
    final rows = await (selectOnly(payments)
          ..where(payments.isDirty.equals(true))
          ..addColumns([payments.id.count()]))
        .getSingle();
    return rows.read(payments.id.count()) ?? 0;
  }

  /// Bersihkan isDirty HANYA bila baris masih dirty dan updated_at tidak berubah
  /// sejak snapshot dikirim.
  Future<void> clearDirtyIfUnchanged(String id, String updatedAtIso) {
    return (update(payments)
          ..where((t) =>
              t.id.equals(id) &
              t.updatedAt.equals(updatedAtIso) &
              t.isDirty.equals(true)))
        .write(const PaymentsCompanion(isDirty: Value(false)));
  }

  /// Terapkan row dari server di dalam transaksi yang sudah berjalan.
  Future<void> applyRemote(PaymentsCompanion companion) async {
    final id = companion.id.value;
    final existing = await (select(payments)
          ..where((t) => t.id.equals(id)))
        .getSingleOrNull();
    if (existing == null) {
      await into(payments).insert(companion);
    } else {
      await (update(payments)..where((t) => t.id.equals(id))).write(companion);
    }
  }

  /// Dipakai setelah pemulihan cadangan: semua baris ikut diunggah ke server.
  Future<void> markAllDirty() {
    return (update(payments)).write(const PaymentsCompanion(isDirty: Value(true)));
  }

  /// Hard delete seluruh baris. Hanya dipanggil dari transaksi wipe saat Keluar.
  Future<void> deleteAll() => delete(payments).go();
}
