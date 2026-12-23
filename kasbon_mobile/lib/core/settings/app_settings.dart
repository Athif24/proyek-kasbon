class AppSettingKeys {
  AppSettingKeys._();

  static const String notificationsEnabled = 'notifications_enabled';
  static const String reminderHour = 'reminder_hour';
  static const String reminderMinute = 'reminder_minute';
  static const String waTemplatePiutang = 'wa_template_piutang';
  static const String waTemplateHutang = 'wa_template_hutang';
  static const String lastBackupAt = 'last_backup_at';

  // Auth/profil lokal (bukan data cadangan).
  static const String ownerUid = 'owner_uid';
  static const String ownerEmail = 'owner_email';
  static const String profileSyncUid = 'profile_sync_uid';
  static const String pendingProfileNama = 'pending_profile_nama';
  static const String pendingProfileNomorWa = 'pending_profile_nomor_wa';
}

class AppSettingDefaults {
  AppSettingDefaults._();

  static const bool notificationsEnabled = true;
  static const int reminderHour = 9;
  static const int reminderMinute = 0;
  static const String waTemplatePiutang =
      'Halo {nama}, mengingatkan pinjaman sebesar {nominal} yang jatuh tempo pada {tanggal}. Terima kasih.';
  static const String waTemplateHutang =
      'Halo {nama}, saya ingin membicarakan pembayaran sebesar {nominal} yang jatuh tempo pada {tanggal}.';

  static String valueFor(String key) {
    switch (key) {
      case AppSettingKeys.notificationsEnabled:
        return notificationsEnabled.toString();
      case AppSettingKeys.reminderHour:
        return reminderHour.toString();
      case AppSettingKeys.reminderMinute:
        return reminderMinute.toString();
      case AppSettingKeys.waTemplatePiutang:
        return waTemplatePiutang;
      case AppSettingKeys.waTemplateHutang:
        return waTemplateHutang;
      default:
        return '';
    }
  }
}

class AppSettingsData {
  const AppSettingsData({
    required this.notificationsEnabled,
    required this.reminderHour,
    required this.reminderMinute,
    required this.waTemplatePiutang,
    required this.waTemplateHutang,
    this.lastBackupAt,
    this.ownerUid,
    this.ownerEmail,
    this.profileSyncUid,
    this.pendingProfileNama,
    this.pendingProfileNomorWa,
  });

  final bool notificationsEnabled;
  final int reminderHour;
  final int reminderMinute;
  final String waTemplatePiutang;
  final String waTemplateHutang;

  /// ISO UTC waktu cadangan terakhir, atau null jika belum pernah.
  final String? lastBackupAt;

  /// UID pemilik data lokal. Null jika belum pernah ada login pertama.
  final String? ownerUid;
  final String? ownerEmail;

  /// UID yang profil server-nya sudah tercatat berhasil.
  final String? profileSyncUid;
  final String? pendingProfileNama;
  final String? pendingProfileNomorWa;

  factory AppSettingsData.defaults() => const AppSettingsData(
    notificationsEnabled: AppSettingDefaults.notificationsEnabled,
    reminderHour: AppSettingDefaults.reminderHour,
    reminderMinute: AppSettingDefaults.reminderMinute,
    waTemplatePiutang: AppSettingDefaults.waTemplatePiutang,
    waTemplateHutang: AppSettingDefaults.waTemplateHutang,
    lastBackupAt: null,
    ownerUid: null,
    ownerEmail: null,
    profileSyncUid: null,
    pendingProfileNama: null,
    pendingProfileNomorWa: null,
  );

  AppSettingsData copyWith({
    bool? notificationsEnabled,
    int? reminderHour,
    int? reminderMinute,
    String? waTemplatePiutang,
    String? waTemplateHutang,
    String? lastBackupAt,
    Object? ownerUid = _sentinel,
    Object? ownerEmail = _sentinel,
    Object? profileSyncUid = _sentinel,
    Object? pendingProfileNama = _sentinel,
    Object? pendingProfileNomorWa = _sentinel,
  }) {
    return AppSettingsData(
      notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
      reminderHour: reminderHour ?? this.reminderHour,
      reminderMinute: reminderMinute ?? this.reminderMinute,
      waTemplatePiutang: waTemplatePiutang ?? this.waTemplatePiutang,
      waTemplateHutang: waTemplateHutang ?? this.waTemplateHutang,
      lastBackupAt: lastBackupAt ?? this.lastBackupAt,
      ownerUid: ownerUid == _sentinel ? this.ownerUid : ownerUid as String?,
      ownerEmail: ownerEmail == _sentinel
          ? this.ownerEmail
          : ownerEmail as String?,
      profileSyncUid: profileSyncUid == _sentinel
          ? this.profileSyncUid
          : profileSyncUid as String?,
      pendingProfileNama: pendingProfileNama == _sentinel
          ? this.pendingProfileNama
          : pendingProfileNama as String?,
      pendingProfileNomorWa: pendingProfileNomorWa == _sentinel
          ? this.pendingProfileNomorWa
          : pendingProfileNomorWa as String?,
    );
  }

  String get reminderTimeLabel =>
      '${reminderHour.toString().padLeft(2, '0')}:${reminderMinute.toString().padLeft(2, '0')}';
}

const Object _sentinel = Object();
