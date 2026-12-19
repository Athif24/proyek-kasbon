import '../../models/debt_with_payments.dart';
import '../../models/enums/reminder_kind.dart';
import '../settings/app_settings.dart';
import 'date_utils.dart';
import 'money_utils.dart';

enum NotificationGroup { hariIni, kemarin, sebelumnya7Hari, akanDatang7Hari }

class NotificationInboxItem {
  const NotificationInboxItem({
    required this.debtId,
    required this.jenis,
    required this.waktu,
    required this.judul,
    required this.isi,
    required this.group,
  });

  final String debtId;
  final ReminderKind jenis;
  final DateTime waktu; // zona lokal/Jakarta (tz)
  final String judul;
  final String isi;
  final NotificationGroup group;
}

class NotificationInboxUtils {
  NotificationInboxUtils._();

  /// Membangun daftar notifikasi turunan dari catatan aktif (tidak dihapus,
  /// sisa > 0) dan slot pengingat aktif. Tanpa tabel baru.
  static List<NotificationInboxItem> build({
    required List<DebtWithPayments> items,
    required DateTime now,
    required AppSettingsData settings,
  }) {
    final today = DateTime(now.year, now.month, now.day);
    final hasil = <NotificationInboxItem>[];

    for (final item in items) {
      if (item.debt.deletedAt != null || item.sisa <= 0) continue;
      final aktifKinds = <ReminderKind>[
        if (item.debt.pengingatH3) ReminderKind.h3,
        if (item.debt.pengingatH1) ReminderKind.h1,
        if (item.debt.pengingatH0) ReminderKind.h0,
      ];
      if (!settings.notificationsEnabled || aktifKinds.isEmpty) continue;

      for (final jenis in aktifKinds) {
        final jatuhTempo = DateUtilsApp.parseIsoDate(item.debt.jatuhTempo);
        final waktu = DateTime(
          jatuhTempo.year,
          jatuhTempo.month,
          jatuhTempo.day - jenis.hariSebelum,
          settings.reminderHour,
          settings.reminderMinute,
        );
        final day = DateTime(waktu.year, waktu.month, waktu.day);
        final diff = day.difference(today).inDays; // negatif = lalu
        NotificationGroup? group;
        if (diff == 0) {
          group = NotificationGroup.hariIni;
        } else if (diff == -1) {
          group = NotificationGroup.kemarin;
        } else if (diff < -1 && diff >= -7) {
          group = NotificationGroup.sebelumnya7Hari;
        } else if (diff > 0 && diff <= 7) {
          group = NotificationGroup.akanDatang7Hari;
        } else {
          continue; // di luar jendela 7 hari
        }

        final tanggalTampil = DateUtilsApp.formatDisplayDate(jatuhTempo);
        final sisaTampil = MoneyUtils.formatRupiah(item.sisa);
        hasil.add(
          NotificationInboxItem(
            debtId: item.debt.id,
            jenis: jenis,
            waktu: waktu,
            judul: 'Pengingat kasbon (${jenis.label})',
            isi: '${jenis.label} - ${item.debt.arah.label}: ${item.debt.nama}, '
                'sisa $sisaTampil. Jatuh tempo $tanggalTampil.',
            group: group,
          ),
        );
      }
    }

    int cmp(NotificationInboxItem a, NotificationInboxItem b) {
      // Akan datang: naik (terdekat dulu). Lainnya: turun (terbaru dulu).
      final aFuture = a.group == NotificationGroup.akanDatang7Hari;
      final bFuture = b.group == NotificationGroup.akanDatang7Hari;
      if (aFuture && bFuture) return a.waktu.compareTo(b.waktu);
      return b.waktu.compareTo(a.waktu);
    }

    hasil.sort(cmp);
    return hasil;
  }

  static List<NotificationInboxItem> byGroup(
    List<NotificationInboxItem> items,
    NotificationGroup group,
  ) {
    final list = items.where((e) => e.group == group).toList();
    list.sort((a, b) => group == NotificationGroup.akanDatang7Hari
        ? a.waktu.compareTo(b.waktu)
        : b.waktu.compareTo(a.waktu));
    return list;
  }

  static String groupLabel(NotificationGroup group) {
    switch (group) {
      case NotificationGroup.hariIni:
        return 'Hari ini';
      case NotificationGroup.kemarin:
        return 'Kemarin';
      case NotificationGroup.sebelumnya7Hari:
        return 'Sebelumnya (7 hari)';
      case NotificationGroup.akanDatang7Hari:
        return 'Akan datang (7 hari)';
    }
  }
}
