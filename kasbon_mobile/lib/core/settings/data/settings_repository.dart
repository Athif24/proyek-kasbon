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
      ownerUid: _readNullableString(map, AppSettingKeys.ownerUid),
      ownerEmail: _readNullableString(map, AppSettingKeys.ownerEmail),
      profileSyncUid: _readNullableString(map, AppSettingKeys.profileSyncUid),
      pendingProfileNama: _readNullableString(
        map,
        AppSettingKeys.pendingProfileNama,
      ),
      pendingProfileNomorWa: _readNullableString(
        map,
        AppSettingKeys.pendingProfileNomorWa,
      ),
      syncCursor: _readNullableString(map, AppSettingKeys.syncCursor),
      syncLastSuccessAt: _readNullableString(
        map,
        AppSettingKeys.syncLastSuccessAt,
      ),
      syncLastErrorCode: _readNullableString(map, AppSettingKeys.syncLastErrorCode),
      syncLastErrorMessage: _readNullableString(
        map,
        AppSettingKeys.syncLastErrorMessage,
      ),
      syncBlockedRows: _readNullableString(map, AppSettingKeys.syncBlockedRows),
    );
  }

  Future<void> setLastBackupAt(String isoUtc) =>
      _set(AppSettingKeys.lastBackupAt, isoUtc);

  /// Terapkan nilai pengingat & template dari berkas cadangan.
  /// Dipakai oleh pemulihan setelah gabung data berhasil.
  /// SENGAJA tidak menyentuh key auth/profil/sinkron lokal (owner_uid,
  /// profile_sync_uid, pending_profile_*, sync_*), agar pemulihan tidak menimpa
  /// atau menghapus kepemilikan maupun progres sinkronisasi.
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

  Future<void> setOwnerUid(String uid) => _set(AppSettingKeys.ownerUid, uid);
  Future<void> setOwnerEmail(String? email) =>
      _setNullable(AppSettingKeys.ownerEmail, email);

  Future<void> setProfileSyncUid(String uid) =>
      _set(AppSettingKeys.profileSyncUid, uid);
  Future<void> clearProfileSyncUid() => _delete(AppSettingKeys.profileSyncUid);

  Future<void> setPendingProfile({
    required String nama,
    String? nomorWa,
  }) async {
    final now = _nowIso();
    await _dao.upsert(AppSettingKeys.pendingProfileNama, nama, now);
    if (nomorWa == null || nomorWa.isEmpty) {
      await _dao.deleteByKey(AppSettingKeys.pendingProfileNomorWa);
    } else {
      await _dao.upsert(AppSettingKeys.pendingProfileNomorWa, nomorWa, now);
    }
  }

  Future<void> clearPendingProfile() async {
    await _dao.deleteByKey(AppSettingKeys.pendingProfileNama);
    await _dao.deleteByKey(AppSettingKeys.pendingProfileNomorWa);
  }

  Future<void> setSyncCursor(String? cursor) =>
      _setNullable(AppSettingKeys.syncCursor, cursor);

  Future<void> setSyncLastSuccessAt(String? isoUtc) =>
      _setNullable(AppSettingKeys.syncLastSuccessAt, isoUtc);

  Future<void> setSyncError({String? code, String? message}) async {
    await _setNullable(AppSettingKeys.syncLastErrorCode, code);
    await _setNullable(AppSettingKeys.syncLastErrorMessage, message);
  }

  Future<void> setSyncBlockedRows(String? encoded) =>
      _setNullable(AppSettingKeys.syncBlockedRows, encoded);

  /// Reset kursor, error, dan daftar baris tertolak (dipakai setelah pemulihan
  /// cadangan agar semua baris diunggah ulang dari awal).
  Future<void> resetSyncProgress() async {
    await setSyncCursor(null);
    await setSyncLastSuccessAt(null);
    await setSyncError();
    await setSyncBlockedRows(null);
  }

  /// Hapus seluruh state akun & sinkronisasi lokal saat Keluar.
  /// SENGAJA tidak menyentuh preferensi pengingat & template pesan.
  Future<void> clearLocalAccountState() async {
    await _dao.deleteByKey(AppSettingKeys.ownerUid);
    await _dao.deleteByKey(AppSettingKeys.ownerEmail);
    await _dao.deleteByKey(AppSettingKeys.profileSyncUid);
    await clearPendingProfile();
    await resetSyncProgress();
  }

  Future<void> _set(String key, String value) async {
    await _dao.upsert(key, value, _nowIso());
  }

  Future<void> _setNullable(String key, String? value) async {
    if (value == null || value.isEmpty) {
      await _dao.deleteByKey(key);
    } else {
      await _dao.upsert(key, value, _nowIso());
    }
  }

  Future<void> _delete(String key) => _dao.deleteByKey(key);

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

  static String? _readNullableString(Map<String, String> map, String key) {
    final value = map[key];
    if (value == null || value.isEmpty) return null;
    return value;
  }
}
