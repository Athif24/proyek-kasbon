import 'package:drift/drift.dart';

import 'debts_table.dart';

@DataClassName('PaymentRow')
class Payments extends Table {
  TextColumn get id => text()();
  TextColumn get debtId =>
      text().references(Debts, #id, onDelete: KeyAction.cascade)();
  IntColumn get nominal => integer()();
  TextColumn get tanggal => text()(); // yyyy-MM-dd
  TextColumn get createdAt => text()(); // ISO datetime UTC
  TextColumn get updatedAt => text()(); // ISO datetime UTC
  TextColumn get deletedAt => text().nullable()();
  BoolColumn get isDirty => boolean().withDefault(const Constant(true))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}
