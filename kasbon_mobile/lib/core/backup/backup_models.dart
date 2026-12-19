/// Versi format berkas cadangan yang didukung aplikasi.
class BackupFormat {
  BackupFormat._();

  static const int current = 1;
  static const Set<int> supported = {1};
}

class BackupSettings {
  const BackupSettings({
    required this.notificationsEnabled,
    required this.reminderHour,
    required this.reminderMinute,
    required this.waTemplatePiutang,
    required this.waTemplateHutang,
  });

  final bool notificationsEnabled;
  final int reminderHour;
  final int reminderMinute;
  final String waTemplatePiutang;
  final String waTemplateHutang;

  Map<String, dynamic> toJson() => {
        'notifications_enabled': notificationsEnabled,
        'reminder_hour': reminderHour,
        'reminder_minute': reminderMinute,
        'wa_template_piutang': waTemplatePiutang,
        'wa_template_hutang': waTemplateHutang,
      };
}

class BackupData {
  const BackupData({
    required this.backupFormatVersion,
    required this.schemaVersion,
    required this.exportedAt,
    required this.debts,
    required this.payments,
    required this.settings,
  });

  final int backupFormatVersion;
  final int schemaVersion;
  final String exportedAt;
  final List<Map<String, dynamic>> debts;
  final List<Map<String, dynamic>> payments;
  final BackupSettings settings;

  Map<String, dynamic> toJson() => {
        'backup_format_version': backupFormatVersion,
        'schema_version': schemaVersion,
        'exported_at': exportedAt,
        'debts': debts,
        'payments': payments,
        'settings': settings.toJson(),
      };
}

/// Hasil validasi. [error] null berarti aman untuk dipulihkan.
class BackupValidation {
  const BackupValidation._({this.data, this.error});

  factory BackupValidation.valid(BackupData data) =>
      BackupValidation._(data: data);

  factory BackupValidation.invalid(String error) =>
      BackupValidation._(error: error);

  final BackupData? data;
  final String? error;
  bool get isValid => data != null;
}

class MergeSummary {
  const MergeSummary({
    this.added = 0,
    this.updated = 0,
    this.skipped = 0,
  });

  final int added;
  final int updated;
  final int skipped;

  MergeSummary operator +(MergeSummary other) => MergeSummary(
        added: added + other.added,
        updated: updated + other.updated,
        skipped: skipped + other.skipped,
      );
}

/// Data statis yang dipakai validator (tidak mengakses DB).
class BackupRules {
  BackupRules._();

  static const Set<String> arahValid = {'hutang_saya', 'piutang'};

  static const List<String> debtRequired = [
    'id',
    'arah',
    'nama',
    'nominal_total',
    'tanggal_pinjam',
    'jatuh_tempo',
    'created_at',
    'updated_at',
    'pengingat_h3',
    'pengingat_h1',
    'pengingat_h0',
  ];

  static const List<String> paymentRequired = [
    'id',
    'debt_id',
    'nominal',
    'tanggal',
    'created_at',
    'updated_at',
  ];
}
