import 'dart:convert';

import 'backup_models.dart';

/// Validasi ketat SEBELUM database disentuh. Fungsi murni: tidak ada I/O,
/// tidak ada akses DB, tidak ada widget.
class BackupValidator {
  BackupValidator._();

  static const int maxFileBytes = 10 * 1024 * 1024; // 10 MB
  static const int maxNamaLength = 100;
  static const int maxCatatanLength = 1000;
  static const int maxNomorWaLength = 20;

  static BackupValidation? validateSize(int bytes) {
    if (bytes > maxFileBytes) {
      return BackupValidation.invalid('Berkas terlalu besar (maks 10 MB).');
    }
    return null;
  }

  static BackupValidation fromRaw(String raw) {
    final dynamic decoded;
    try {
      decoded = jsonDecode(raw);
    } catch (_) {
      return BackupValidation.invalid('Berkas bukan JSON yang valid.');
    }
    return validate(decoded);
  }

  static BackupValidation validate(Object? decoded) {
    if (decoded is! Map<String, dynamic>) {
      return BackupValidation.invalid('Isi cadangan bukan objek JSON.');
    }

    final format = _int(decoded['backup_format_version']);
    if (format == null || !BackupFormat.supported.contains(format)) {
      return BackupValidation.invalid(
        'Versi format cadangan tidak didukung (backup_format_version).',
      );
    }

    final schemaVersion = _int(decoded['schema_version']);
    if (schemaVersion == null || schemaVersion < 1) {
      return BackupValidation.invalid('schema_version tidak valid.');
    }

    final exportedAt = decoded['exported_at'];
    if (!_isIsoDateTime(exportedAt)) {
      return BackupValidation.invalid(
        'exported_at tidak valid (harus tanggal ISO-8601).',
      );
    }

    final rawDebts = decoded['debts'];
    final rawPayments = decoded['payments'];
    final rawSettings = decoded['settings'];
    if (rawDebts is! List || rawPayments is! List) {
      return BackupValidation.invalid('debts dan payments harus berupa daftar.');
    }
    if (rawSettings is! Map<String, dynamic>) {
      return BackupValidation.invalid('settings wajib berupa objek.');
    }

    final debts = <Map<String, dynamic>>[];
    final debtIds = <String>{};
    for (final entry in rawDebts) {
      if (entry is! Map<String, dynamic>) {
        return BackupValidation.invalid('Ada baris catatan bukan objek.');
      }
      final error = _validateDebt(entry);
      if (error != null) return BackupValidation.invalid(error);
      final id = entry['id'] as String;
      if (!debtIds.add(id)) {
        return BackupValidation.invalid('Ada id catatan duplikat: $id');
      }
      debts.add(entry);
    }

    final payments = <Map<String, dynamic>>[];
    final paymentIds = <String>{};
    for (final entry in rawPayments) {
      if (entry is! Map<String, dynamic>) {
        return BackupValidation.invalid('Ada baris pembayaran bukan objek.');
      }
      final error = _validatePayment(entry);
      if (error != null) return BackupValidation.invalid(error);
      final id = entry['id'] as String;
      if (!paymentIds.add(id)) {
        return BackupValidation.invalid('Ada id pembayaran duplikat: $id');
      }
      final debtId = entry['debt_id'] as String;
      if (!debtIds.contains(debtId)) {
        return BackupValidation.invalid(
          'Pembayaran $id merujuk catatan yang tidak ada di berkas.',
        );
      }
      payments.add(entry);
    }

    final settings = _validateSettings(rawSettings);
    if (settings == null) {
      return BackupValidation.invalid('Isi settings tidak valid.');
    }

    return BackupValidation.valid(
      BackupData(
        backupFormatVersion: format,
        schemaVersion: schemaVersion,
        exportedAt: exportedAt,
        debts: debts,
        payments: payments,
        settings: settings,
      ),
    );
  }

  static String? _validateDebt(Map<String, dynamic> entry) {
    for (final key in BackupRules.debtRequired) {
      if (!entry.containsKey(key)) {
        return 'Field wajib catatan "$key" tidak ada.';
      }
    }
    final id = entry['id'];
    if (!_isNonEmptyString(id)) return 'id catatan tidak boleh kosong.';
    final nama = entry['nama'];
    if (!_isNonEmptyString(nama)) return 'nama catatan tidak valid.';
    if ((nama as String).length > maxNamaLength) {
      return 'Nama catatan terlalu panjang (maks $maxNamaLength karakter).';
    }
    if (!BackupRules.arahValid.contains(entry['arah'])) {
      return 'Arah catatan tidak valid.';
    }
    final nominal = _int(entry['nominal_total']);
    if (nominal == null || nominal < 0) {
      return 'nominal_total harus bilangan bulat >= 0.';
    }
    if (!_isIsoDate(entry['tanggal_pinjam']) ||
        !_isIsoDate(entry['jatuh_tempo'])) {
      return 'Tanggal catatan harus berformat yyyy-MM-dd.';
    }
    final nomorWa = entry['nomor_wa'];
    if (nomorWa != null) {
      if (nomorWa is! String) return 'nomor_wa tidak valid.';
      if (nomorWa.length > maxNomorWaLength) {
        return 'Nomor WhatsApp terlalu panjang (maks $maxNomorWaLength karakter).';
      }
    }
    final catatan = entry['catatan'];
    if (catatan != null) {
      if (catatan is! String) return 'catatan tidak valid.';
      if (catatan.length > maxCatatanLength) {
        return 'Catatan terlalu panjang (maks $maxCatatanLength karakter).';
      }
    }
    for (final key in ['created_at', 'updated_at']) {
      if (!_isIsoDateTime(entry[key])) {
        return '$key tidak valid (harus tanggal ISO-8601).';
      }
    }
    if (entry['deleted_at'] != null && !_isIsoDateTime(entry['deleted_at'])) {
      return 'deleted_at tidak valid (harus tanggal ISO-8601).';
    }
    for (final key in ['pengingat_h3', 'pengingat_h1', 'pengingat_h0']) {
      if (entry[key] is! bool) return '$key harus benar/salah.';
    }
    return null;
  }

  static String? _validatePayment(Map<String, dynamic> entry) {
    for (final key in BackupRules.paymentRequired) {
      if (!entry.containsKey(key)) {
        return 'Field wajib pembayaran "$key" tidak ada.';
      }
    }
    if (!_isNonEmptyString(entry['id'])) {
      return 'id pembayaran tidak boleh kosong.';
    }
    if (!_isNonEmptyString(entry['debt_id'])) return 'debt_id tidak valid.';
    final nominal = _int(entry['nominal']);
    if (nominal == null || nominal < 0) {
      return 'nominal pembayaran harus bilangan bulat >= 0.';
    }
    if (!_isIsoDate(entry['tanggal'])) {
      return 'Tanggal pembayaran harus berformat yyyy-MM-dd.';
    }
    for (final key in ['created_at', 'updated_at']) {
      if (!_isIsoDateTime(entry[key])) {
        return '$key tidak valid (harus tanggal ISO-8601).';
      }
    }
    if (entry['deleted_at'] != null && !_isIsoDateTime(entry['deleted_at'])) {
      return 'deleted_at tidak valid (harus tanggal ISO-8601).';
    }
    return null;
  }

  static BackupSettings? _validateSettings(Map<String, dynamic> map) {
    final enabled = map['notifications_enabled'];
    final hour = _int(map['reminder_hour']);
    final minute = _int(map['reminder_minute']);
    final piutang = map['wa_template_piutang'];
    final hutang = map['wa_template_hutang'];
    if (enabled is! bool) return null;
    if (hour == null || hour < 0 || hour > 23) return null;
    if (minute == null || minute < 0 || minute > 59) return null;
    if (piutang is! String || hutang is! String) return null;
    return BackupSettings(
      notificationsEnabled: enabled,
      reminderHour: hour,
      reminderMinute: minute,
      waTemplatePiutang: piutang,
      waTemplateHutang: hutang,
    );
  }

  static int? _int(Object? value) {
    if (value is int) return value;
    if (value is num && value == value.roundToDouble()) return value.toInt();
    return null;
  }

  static bool _isNonEmptyString(Object? value) =>
      value is String && value.isNotEmpty;

  static bool _isIsoDate(Object? value) {
    if (!_isNonEmptyString(value)) return false;
    final text = value as String;
    final parsed = DateTime.tryParse(text);
    if (parsed == null) return false;
    return text.length == 10 &&
        parsed.year.toString().padLeft(4, '0') == text.substring(0, 4) &&
        parsed.month.toString().padLeft(2, '0') == text.substring(5, 7) &&
        parsed.day.toString().padLeft(2, '0') == text.substring(8, 10);
  }

  static bool _isIsoDateTime(Object? value) {
    if (!_isNonEmptyString(value)) return false;
    final text = value as String;
    final parsed = DateTime.tryParse(text);
    if (parsed == null) return false;
    // Harus punya komponen waktu (T) agar bukan hanya tanggal.
    return text.contains('T');
  }
}
