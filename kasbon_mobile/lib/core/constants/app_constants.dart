class AppConstants {
  AppConstants._();

  static const String appName = 'Kasbon';
  /// Samakan dengan bagian versi di pubspec.yaml (tanpa nomor build).
  static const String appVersion = '1.0.0';
  static const String dbName = 'kasbon.db';

  static const int reminderHourDefault = 9;
  static const int reminderMinuteDefault = 0;

  // Keys penyimpanan lokal (digunakan tahap berikutnya).
  static const String keyNotifEnabled = 'notif_enabled';
  static const String keyReminderHour = 'reminder_hour';
  static const String keyReminderMinute = 'reminder_minute';
  static const String keyTemplateWa = 'template_wa';
  static const String keyDarkMode = 'dark_mode';
  static const String keyLastSyncAt = 'last_sync_at';
}
