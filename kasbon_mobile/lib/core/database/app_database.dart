import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../constants/app_constants.dart';
import 'daos/debt_dao.dart';
import 'daos/payment_dao.dart';
import 'daos/settings_dao.dart';
import 'tables/app_settings_table.dart';
import 'tables/debts_table.dart';
import 'tables/payments_table.dart';

part 'app_database.g.dart';

@DriftDatabase(
  tables: [Debts, Payments, AppSettings],
  daos: [DebtDao, PaymentDao, SettingsDao],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor]) : super(executor ?? _openConnection());

  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration {
    return MigrationStrategy(
      onCreate: (m) async {
        await m.createAll();
      },
      onUpgrade: (m, from, to) async {
        if (from < 2) {
          await m.createTable(appSettings);
        }
      },
    );
  }

  static QueryExecutor _openConnection() {
    return LazyDatabase(() async {
      final dir = await getApplicationDocumentsDirectory();
      final file = File(p.join(dir.path, AppConstants.dbName));
      return NativeDatabase.createInBackground(file);
    });
  }
}
