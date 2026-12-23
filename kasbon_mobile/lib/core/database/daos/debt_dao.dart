import 'package:drift/drift.dart';

import '../app_database.dart';
import '../tables/debts_table.dart';

part 'debt_dao.g.dart';

@DriftAccessor(tables: [Debts])
class DebtDao extends DatabaseAccessor<AppDatabase> with _$DebtDaoMixin {
  DebtDao(super.db);

  Future<List<DebtRow>> getAllActive() {
    return (select(debts)..where((t) => t.deletedAt.isNull())).get();
  }

  Stream<List<DebtRow>> watchAllActive() {
    return (select(debts)..where((t) => t.deletedAt.isNull())).watch();
  }

  Future<DebtRow?> getById(String id) {
    return (select(debts)..where((t) => t.id.equals(id))).getSingleOrNull();
  }

  Future<void> insertDebt(DebtsCompanion entry) {
    return into(debts).insert(entry);
  }

  Future<void> updateDebt(DebtsCompanion entry) {
    return (update(debts)..where((t) => t.id.equals(entry.id.value)))
        .write(entry);
  }

  Future<void> softDeleteDebt(String id, String deletedAtIso) {
    return (update(debts)..where((t) => t.id.equals(id))).write(
      DebtsCompanion(
        deletedAt: Value(deletedAtIso),
        updatedAt: Value(deletedAtIso),
        isDirty: const Value(true),
      ),
    );
  }

  /// Baris yang perlu diunggah, termasuk tombstone (deleted_at != null).
  Future<List<DebtRow>> getDirtyRows() {
    return (select(debts)
          ..where((t) => t.isDirty.equals(true))
          ..orderBy([
            (t) => OrderingTerm.asc(t.createdAt),
            (t) => OrderingTerm.asc(t.id),
          ]))
        .get();
  }

  Future<int> countDirty() async {
    final rows = await (selectOnly(debts)
          ..where(debts.isDirty.equals(true))
          ..addColumns([debts.id.count()]))
        .getSingle();
    return rows.read(debts.id.count()) ?? 0;
  }

  /// Bersihkan isDirty HANYA bila baris masih dirty dan updated_at tidak berubah
  /// sejak snapshot dikirim.
  Future<void> clearDirtyIfUnchanged(String id, String updatedAtIso) {
    return (update(debts)
          ..where((t) =>
              t.id.equals(id) &
              t.updatedAt.equals(updatedAtIso) &
              t.isDirty.equals(true)))
        .write(const DebtsCompanion(isDirty: Value(false)));
  }

  /// Terapkan row dari server di dalam transaksi yang sudah berjalan.
  /// SENGAJA insert biasa / update berdasarkan id (bukan insertOnConflictUpdate
  /// atau replace) agar FK cascade tidak menghapus payments saat debt di-update.
  Future<void> applyRemote(DebtsCompanion companion) async {
    final id = companion.id.value;
    final existing = await getById(id);
    if (existing == null) {
      await into(debts).insert(companion);
    } else {
      await (update(debts)..where((t) => t.id.equals(id))).write(companion);
    }
  }

  /// Dipakai setelah pemulihan cadangan: semua baris ikut diunggah ke server.
  Future<void> markAllDirty() {
    return (update(debts)).write(const DebtsCompanion(isDirty: Value(true)));
  }

  /// Hard delete seluruh baris. Hanya dipanggil dari transaksi wipe saat Keluar
  /// (setelah payments dihapus lebih dulu).
  Future<void> deleteAll() => delete(debts).go();
}
