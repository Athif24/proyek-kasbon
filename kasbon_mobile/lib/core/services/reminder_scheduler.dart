import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../../features/debts/data/debt_repository.dart';
import '../../models/debt_with_payments.dart';
import '../../models/enums/reminder_kind.dart';
import '../settings/app_settings.dart';
import '../settings/data/settings_repository.dart';
import '../utils/reminder_schedule_utils.dart';
import 'notification_api.dart';
import 'notification_service.dart';

abstract class ReminderSchedulerApi {
  /// Jadwalkan ulang satu catatan setelah tambah/edit/bayar/hapus.
  Future<void> rescheduleDebt(String debtId, {tz.TZDateTime? now});

  /// Dipanggil saat Splash dan setiap kali aplikasi dibuka.
  Future<void> rescheduleAll({tz.TZDateTime? now});
}

class ReminderScheduler implements ReminderSchedulerApi {
  ReminderScheduler(this._repository, this._notifications, this._settings);

  final DebtRepository _repository;
  final NotificationApi _notifications;
  final SettingsRepository _settings;

  tz.TZDateTime _now() {
    try {
      return tz.TZDateTime.now(tz.getLocation(NotificationService.zonaWaktu));
    } catch (_) {
      // Dipakai saat reschedule berjalan di konteks test/widget tanpa init
      // timezone penuh. Tidak mengubah zona produksi (Asia/Jakarta).
      tzdata.initializeTimeZones();
      return tz.TZDateTime.now(tz.getLocation(NotificationService.zonaWaktu));
    }
  }

  @override
  Future<void> rescheduleDebt(String debtId, {tz.TZDateTime? now}) async {
    final item = await _repository.getById(debtId);
    final settings = await _settings.get();
    await _rekonsiliasi(debtId, item, now ?? _now(), settings);
  }

  @override
  Future<void> rescheduleAll({tz.TZDateTime? now}) async {
    final items = await _repository.getAllActive();
    final settings = await _settings.get();
    final waktu = now ?? _now();

    for (final item in items) {
      await _rekonsiliasi(item.debt.id, item, waktu, settings);
    }
  }

  Future<void> _rekonsiliasi(
    String debtId,
    DebtWithPayments? item,
    tz.TZDateTime now,
    AppSettingsData settings,
  ) async {
    final jadwalMasaDepan = {
      for (final jadwal
          in item == null ? const [] : buildReminderJadwal(item, now, settings: settings))
        jadwal.jenis: jadwal,
    };
    final aktif = item != null && item.debt.deletedAt == null && item.sisa > 0;

    for (final jenis in ReminderKind.values) {
      final jadwal = jadwalMasaDepan[jenis];
      if (jadwal != null) {
        await _notifications.schedule(jadwal);
        continue;
      }

      final diaktifkan = settings.notificationsEnabled &&
          aktif &&
          switch (jenis) {
            ReminderKind.h3 => item.debt.pengingatH3,
            ReminderKind.h1 => item.debt.pengingatH1,
            ReminderKind.h0 => item.debt.pengingatH0,
          };

      // Jenis yang aktif tapi waktunya sudah lewat dibiarkan: jangan hapus
      // notifikasi yang mungkin masih tampil di tray. Yang dibatalkan hanya
      // slot yang memang dimatikan / catatan tidak aktif / dihapus / lunas.
      if (!diaktifkan) {
        await _notifications.cancel(notificationId(debtId, jenis));
      }
    }
  }
}
