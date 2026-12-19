import 'package:drift/drift.dart';

@DataClassName('AppSettingRow')
class AppSettings extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();
  TextColumn get updatedAt => text()(); // ISO datetime UTC

  @override
  Set<Column<Object>> get primaryKey => {key};
}
