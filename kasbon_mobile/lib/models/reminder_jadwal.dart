import 'package:timezone/timezone.dart' as tz;

import 'enums/reminder_kind.dart';

/// Satu pengingat siap dijadwalkan. Dibuat oleh fungsi murni, tanpa plugin.
class ReminderJadwal {
  const ReminderJadwal({
    required this.debtId,
    required this.jenis,
    required this.waktu,
    required this.judul,
    required this.isi,
    required this.notificationId,
  });

  final String debtId;
  final ReminderKind jenis;
  final tz.TZDateTime waktu;
  final String judul;
  final String isi;
  final int notificationId;
}
