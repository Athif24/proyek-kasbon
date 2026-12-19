import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'package:kasbon_mobile/core/settings/app_settings.dart';
import 'package:kasbon_mobile/core/utils/reminder_schedule_utils.dart';
import 'package:kasbon_mobile/models/debt.dart';
import 'package:kasbon_mobile/models/debt_with_payments.dart';
import 'package:kasbon_mobile/models/enums/debt_direction.dart';
import 'package:kasbon_mobile/models/enums/debt_status.dart';

void main() {
  setUpAll(() => tzdata.initializeTimeZones());

  late tz.Location jakarta;
  late tz.TZDateTime now;

  setUp(() {
    jakarta = tz.getLocation('Asia/Jakarta');
    now = tz.TZDateTime(jakarta, 2026, 12, 18, 10);
  });

  DebtWithPayments item({
    String jatuhTempo = '2026-12-21',
    int sisa = 100000,
    String? deletedAt,
    bool h3 = true,
    bool h1 = true,
    bool h0 = true,
  }) {
    return DebtWithPayments(
      debt: Debt(
        id: 'debt-1',
        arah: DebtDirection.piutang,
        nama: 'Budi',
        nomorWa: '6281234567890',
        nominalTotal: 100000,
        tanggalPinjam: '2026-12-01',
        jatuhTempo: jatuhTempo,
        catatan: null,
        pengingatH3: h3,
        pengingatH1: h1,
        pengingatH0: h0,
        createdAt: '2026-12-01T00:00:00.000Z',
        updatedAt: '2026-12-01T00:00:00.000Z',
        deletedAt: deletedAt,
        isDirty: true,
      ),
      payments: const [],
      totalBayar: 0,
      sisa: sisa,
      status: DebtStatus.aktif,
      progres: 0,
    );
  }

  test('hanya menjadwalkan pengingat futuro pukul default 09.00 WIB', () {
    final jadwal = buildReminderJadwal(item(), now);

    expect(jadwal, hasLength(2));
    expect(jadwal.map((e) => e.jenis.label), ['H-1', 'Hari H']);
    for (final j in jadwal) {
      expect(j.waktu.hour, 9);
      expect(j.waktu.minute, 0);
      expect(j.waktu.isAfter(now), isTrue);
      expect(j.isi, contains('Budi'));
      expect(j.isi, contains('Rp 100.000'));
    }
  });

  test('memakai jam pengingat dari settings', () {
    final jadwal = buildReminderJadwal(
      item(),
      now,
      settings: AppSettingsData.defaults().copyWith(
        reminderHour: 20,
        reminderMinute: 30,
      ),
    );
    // H-3 (18 Des 20:30) masih futuro terhadap now (18 Des 10:00), jadi ikut.
    expect(jadwal.map((e) => e.jenis.label), ['H-3', 'H-1', 'Hari H']);
    expect(jadwal.first.waktu.hour, 20);
    expect(jadwal.first.waktu.minute, 30);
  });

  test('mengembalikan kosong saat notifikasi dimatikan', () {
    final jadwal = buildReminderJadwal(
      item(),
      now,
      settings: AppSettingsData.defaults().copyWith(notificationsEnabled: false),
    );
    expect(jadwal, isEmpty);
  });

  test('tidak menjadwalkan catatan lunas atau sudah dihapus', () {
    expect(buildReminderJadwal(item(sisa: 0), now), isEmpty);
    expect(
      buildReminderJadwal(
        item(deletedAt: '2026-12-18T00:00:00.000Z'),
        now,
      ),
      isEmpty,
    );
  });

  test('tidak menjadwalkan jenis yang dinonaktifkan', () {
    final jadwal = buildReminderJadwal(item(h1: false, h0: false), now);
    expect(jadwal, isEmpty);
  });
}
