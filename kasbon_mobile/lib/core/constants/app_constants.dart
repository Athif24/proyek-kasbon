class AppConstants {
  AppConstants._();

  static const String appName = 'Kasbon';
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
