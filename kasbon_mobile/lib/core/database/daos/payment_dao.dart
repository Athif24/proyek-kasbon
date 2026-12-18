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
}
