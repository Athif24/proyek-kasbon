import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../database/app_database.dart';
import '../settings/app_settings.dart';
import '../utils/date_utils.dart';
import 'backup_models.dart';

class BackupSerializer {
  BackupSerializer._();

  /// Semua baris debts & payments (termasuk soft delete) diambil apa adanya.
  static BackupData build(
    List<DebtRow> debts,
    List<PaymentRow> payments,
    AppSettingsData settings,
  ) {
    return BackupData(
      backupFormatVersion: BackupFormat.current,
      schemaVersion: 2,
      exportedAt: DateTime.now().toUtc().toIso8601String(),
      debts: [for (final row in debts) _debtToJson(row)],
      payments: [for (final row in payments) _paymentToJson(row)],
      settings: BackupSettings(
        notificationsEnabled: settings.notificationsEnabled,
        reminderHour: settings.reminderHour,
        reminderMinute: settings.reminderMinute,
        waTemplatePiutang: settings.waTemplatePiutang,
        waTemplateHutang: settings.waTemplateHutang,
      ),
    );
  }

  static Map<String, dynamic> _debtToJson(DebtRow row) => {
        'id': row.id,
        'arah': row.arah,
        'nama': row.nama,
        'nomor_wa': row.nomorWa,
        'nominal_total': row.nominalTotal,
        'tanggal_pinjam': row.tanggalPinjam,
        'jatuh_tempo': row.jatuhTempo,
        'catatan': row.catatan,
        'pengingat_h3': row.pengingatH3,
        'pengingat_h1': row.pengingatH1,
        'pengingat_h0': row.pengingatH0,
        'created_at': row.createdAt,
        'updated_at': row.updatedAt,
        'deleted_at': row.deletedAt,
        'is_dirty': row.isDirty,
      };

  static Map<String, dynamic> _paymentToJson(PaymentRow row) => {
        'id': row.id,
        'debt_id': row.debtId,
        'nominal': row.nominal,
        'tanggal': row.tanggal,
        'created_at': row.createdAt,
        'updated_at': row.updatedAt,
        'deleted_at': row.deletedAt,
        'is_dirty': row.isDirty,
      };

  /// Nama berkas memakai waktu Asia/Jakarta: kasbon-backup-YYYYMMDD-HHmm.json.
  static String fileName({DateTime? nowJakarta}) {
    final now = nowJakarta ?? DateUtilsApp.nowJakarta();
    final y = now.year.toString().padLeft(4, '0');
    final m = now.month.toString().padLeft(2, '0');
    final d = now.day.toString().padLeft(2, '0');
    final h = now.hour.toString().padLeft(2, '0');
    final min = now.minute.toString().padLeft(2, '0');
    return 'kasbon-backup-$y$m$d-$h$min.json';
  }

  /// Tulis ke direktori sementara aplikasi (bukan penyimpanan publik).
  static Future<File> write(BackupData data, {String? fileName}) async {
    final dir = await getTemporaryDirectory();
    final file = File(p.join(dir.path, fileName ?? BackupSerializer.fileName()));
    await file.writeAsString(
      jsonEncode(data.toJson()),
      flush: true,
    );
    return file;
  }
}
