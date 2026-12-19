import 'package:timezone/timezone.dart' as tz;

import '../../models/debt_with_payments.dart';
import '../../models/enums/reminder_kind.dart';
import '../../models/reminder_jadwal.dart';
import '../services/notification_api.dart';
import '../settings/app_settings.dart';
import 'date_utils.dart';
import 'money_utils.dart';

/// Membuat jadwal pengingat murni (tanpa plugin) untuk satu catatan.
///
/// Yang dijadwalkan hanya saat notifikasi aktif, catatan aktif, sisa > 0,
/// dan waktu masih di depan [now]. Jam pengingat dibaca dari [settings].
List<ReminderJadwal> buildReminderJadwal(
  DebtWithPayments item,
  tz.TZDateTime now, {
  AppSettingsData? settings,
}) {
  final cfg = settings ?? AppSettingsData.defaults();
  if (!cfg.notificationsEnabled) return const <ReminderJadwal>[];
  if (item.debt.deletedAt != null || item.sisa <= 0) {
    return const <ReminderJadwal>[];
  }

  final lokasi = now.location;
  final jatuhTempo = DateUtilsApp.parseIsoDate(item.debt.jatuhTempo);
  final tanggalTampil = DateUtilsApp.formatDisplayDate(jatuhTempo);
  final sisaTampil = MoneyUtils.formatRupiah(item.sisa);
  final hasil = <ReminderJadwal>[];

  final aktif = <ReminderKind>[
    if (item.debt.pengingatH3) ReminderKind.h3,
    if (item.debt.pengingatH1) ReminderKind.h1,
    if (item.debt.pengingatH0) ReminderKind.h0,
  ];

  for (final jenis in aktif) {
    final waktu = tz.TZDateTime(
      lokasi,
      jatuhTempo.year,
      jatuhTempo.month,
      jatuhTempo.day - jenis.hariSebelum,
      cfg.reminderHour,
      cfg.reminderMinute,
    );
    if (!waktu.isAfter(now)) continue;

    hasil.add(
      ReminderJadwal(
        debtId: item.debt.id,
        jenis: jenis,
        waktu: waktu,
        judul: 'Pengingat kasbon (${jenis.label})',
        isi: '${jenis.label} - ${item.debt.arah.label}: ${item.debt.nama}, '
            'sisa $sisaTampil. Jatuh tempo $tanggalTampil.',
        notificationId: notificationId(item.debt.id, jenis),
      ),
    );
  }

  return hasil;
}
