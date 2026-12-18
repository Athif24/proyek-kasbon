import 'package:drift/drift.dart';

@DataClassName('DebtRow')
class Debts extends Table {
  TextColumn get id => text()();
  TextColumn get arah => text()(); // 'hutang_saya' | 'piutang'
  TextColumn get nama => text()();
  TextColumn get nomorWa => text().nullable()();
  IntColumn get nominalTotal => integer()();
  TextColumn get tanggalPinjam => text()(); // yyyy-MM-dd
  TextColumn get jatuhTempo => text()(); // yyyy-MM-dd
  TextColumn get catatan => text().nullable()();
  BoolColumn get pengingatH3 => boolean().withDefault(const Constant(true))();
  BoolColumn get pengingatH1 => boolean().withDefault(const Constant(true))();
  BoolColumn get pengingatH0 => boolean().withDefault(const Constant(true))();
  TextColumn get createdAt => text()(); // ISO datetime UTC
  TextColumn get updatedAt => text()(); // ISO datetime UTC
  TextColumn get deletedAt => text().nullable()();
  BoolColumn get isDirty => boolean().withDefault(const Constant(true))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}
