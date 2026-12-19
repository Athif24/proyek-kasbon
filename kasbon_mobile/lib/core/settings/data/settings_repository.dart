import '../../database/app_database.dart';
import '../../database/daos/settings_dao.dart';
import '../app_settings.dart';

class SettingsRepository {
  SettingsRepository(AppDatabase db) : _dao = SettingsDao(db);

  final SettingsDao _dao;

  Future<AppSettingsData> get() async {
    final rows = await _dao.getAll();
    final map = {for (final row in rows) row.key: row.value};
    return AppSettingsData(
      notificationsEnabled: _readBool(
        map,
        AppSettingKeys.notificationsEnabled,
        AppSettingDefaults.notificationsEnabled,
      ),
      reminderHour: _readInt(
        map,
        AppSettingKeys.reminderHour,
        AppSettingDefaults.reminderHour,
        min: 0,
        max: 23,
      ),
      reminderMinute: _readInt(
        map,
        AppSettingKeys.reminderMinute,
        AppSettingDefaults.reminderMinute,
        min: 0,
        max: 59,
      ),
      waTemplatePiutang: _readString(
        map,
        AppSettingKeys.waTemplatePiutang,
        AppSettingDefaults.waTemplatePiutang,
      ),
      waTemplateHutang: _readString(
        map,
        AppSettingKeys.waTemplateHutang,
        AppSettingDefaults.waTemplateHutang,
      ),
      lastBackupAt: map[AppSettingKeys.lastBackupAt],
    );
  }

  Future<void> setLastBackupAt(String isoUtc) =>
      _set(AppSettingKeys.lastBackupAt, isoUtc);

  /// Terapkan nilai pengingat & template dari berkas cadangan.
  /// Dipakai oleh pemulihan setelah gabung data berhasil.
  Future<void> applyFromBackup(AppSettingsData values) async {
    final now = _nowIso();
    await _dao.upsert(
      AppSettingKeys.notificationsEnabled,
      values.notificationsEnabled.toString(),
      now,
    );
    await _dao.upsert(
      AppSettingKeys.reminderHour,
      values.reminderHour.toString(),
      now,
    );
    await _dao.upsert(
      AppSettingKeys.reminderMinute,
      values.reminderMinute.toString(),
      now,
    );
    await _dao.upsert(
      AppSettingKeys.waTemplatePiutang,
      values.waTemplatePiutang,
      now,
    );
    await _dao.upsert(
      AppSettingKeys.waTemplateHutang,
      values.waTemplateHutang,
      now,
    );
  }

  Future<void> setNotificationsEnabled(bool value) =>
      _set(AppSettingKeys.notificationsEnabled, value.toString());

  Future<void> setReminderTime({required int hour, required int minute}) async {
    final now = _nowIso();
    await _dao.upsert(AppSettingKeys.reminderHour, hour.toString(), now);
    await _dao.upsert(AppSettingKeys.reminderMinute, minute.toString(), now);
  }

  Future<void> setWaTemplatePiutang(String value) =>
      _set(AppSettingKeys.waTemplatePiutang, value);

  Future<void> setWaTemplateHutang(String value) =>
      _set(AppSettingKeys.waTemplateHutang, value);

  Future<void> resetWaTemplatePiutang() => _set(
        AppSettingKeys.waTemplatePiutang,
        AppSettingDefaults.waTemplatePiutang,
      );

  Future<void> resetWaTemplateHutang() => _set(
        AppSettingKeys.waTemplateHutang,
        AppSettingDefaults.waTemplateHutang,
      );

  Future<void> _set(String key, String value) async {
    await _dao.upsert(key, value, _nowIso());
  }

  String _nowIso() => DateTime.now().toUtc().toIso8601String();

  static bool _readBool(Map<String, String> map, String key, bool fallback) {
    final value = map[key];
    if (value == null) return fallback;
    if (value == 'true') return true;
    if (value == 'false') return false;
    return fallback;
  }

  static int _readInt(
    Map<String, String> map,
    String key,
    int fallback, {
    required int min,
    required int max,
  }) {
    final value = int.tryParse(map[key] ?? '');
    if (value == null || value < min || value > max) return fallback;
    return value;
  }

  static String _readString(
    Map<String, String> map,
    String key,
    String fallback,
  ) {
    final value = map[key];
    if (value == null || value.isEmpty) return fallback;
    return value;
  }
}
