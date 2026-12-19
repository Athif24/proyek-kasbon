class AppSettingKeys {
  AppSettingKeys._();

  static const String notificationsEnabled = 'notifications_enabled';
  static const String reminderHour = 'reminder_hour';
  static const String reminderMinute = 'reminder_minute';
  static const String waTemplatePiutang = 'wa_template_piutang';
  static const String waTemplateHutang = 'wa_template_hutang';
  static const String lastBackupAt = 'last_backup_at';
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
  });

  final bool notificationsEnabled;
  final int reminderHour;
  final int reminderMinute;
  final String waTemplatePiutang;
  final String waTemplateHutang;

  /// ISO UTC waktu cadangan terakhir, atau null jika belum pernah.
  final String? lastBackupAt;

  factory AppSettingsData.defaults() => const AppSettingsData(
        notificationsEnabled: AppSettingDefaults.notificationsEnabled,
        reminderHour: AppSettingDefaults.reminderHour,
        reminderMinute: AppSettingDefaults.reminderMinute,
        waTemplatePiutang: AppSettingDefaults.waTemplatePiutang,
        waTemplateHutang: AppSettingDefaults.waTemplateHutang,
        lastBackupAt: null,
      );

  AppSettingsData copyWith({
    bool? notificationsEnabled,
    int? reminderHour,
    int? reminderMinute,
    String? waTemplatePiutang,
    String? waTemplateHutang,
    String? lastBackupAt,
  }) {
    return AppSettingsData(
      notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
      reminderHour: reminderHour ?? this.reminderHour,
      reminderMinute: reminderMinute ?? this.reminderMinute,
      waTemplatePiutang: waTemplatePiutang ?? this.waTemplatePiutang,
      waTemplateHutang: waTemplateHutang ?? this.waTemplateHutang,
      lastBackupAt: lastBackupAt ?? this.lastBackupAt,
    );
  }

  String get reminderTimeLabel =>
      '${reminderHour.toString().padLeft(2, '0')}:${reminderMinute.toString().padLeft(2, '0')}';
}
