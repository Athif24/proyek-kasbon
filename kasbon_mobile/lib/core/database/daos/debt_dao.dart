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
}
