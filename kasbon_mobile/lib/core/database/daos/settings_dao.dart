import 'package:drift/drift.dart';

import '../app_database.dart';
import '../tables/app_settings_table.dart';

part 'settings_dao.g.dart';

@DriftAccessor(tables: [AppSettings])
class SettingsDao extends DatabaseAccessor<AppDatabase>
    with _$SettingsDaoMixin {
  SettingsDao(super.db);

  Future<List<AppSettingRow>> getAll() => select(appSettings).get();

  Future<AppSettingRow?> getByKey(String key) {
    return (select(
      appSettings,
    )..where((t) => t.key.equals(key))).getSingleOrNull();
  }

  Future<void> upsert(String key, String value, String updatedAtIso) {
    return into(appSettings).insertOnConflictUpdate(
      AppSettingsCompanion.insert(
        key: key,
        value: value,
        updatedAt: updatedAtIso,
      ),
    );
  }

  Future<int> deleteByKey(String key) {
    return (delete(appSettings)..where((t) => t.key.equals(key))).go();
  }
}
