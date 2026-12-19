import 'package:flutter_test/flutter_test.dart';

import 'package:kasbon_mobile/core/settings/app_settings.dart';
import 'package:kasbon_mobile/core/utils/notification_inbox_utils.dart';
import 'package:kasbon_mobile/models/debt.dart';
import 'package:kasbon_mobile/models/debt_with_payments.dart';
import 'package:kasbon_mobile/models/enums/debt_direction.dart';
import 'package:kasbon_mobile/models/enums/debt_status.dart';
import 'package:kasbon_mobile/models/enums/reminder_kind.dart';

DebtWithPayments _item({
  required String id,
  required String jatuhTempo,
  bool h3 = false,
  bool h1 = false,
  bool h0 = false,
  int sisa = 100000,
  bool deleted = false,
}) {
  return DebtWithPayments(
    debt: Debt(
      id: id,
      arah: DebtDirection.piutang,
      nama: 'Orang $id',
      nomorWa: '0812',
      nominalTotal: 100000,
      tanggalPinjam: '2026-12-01',
      jatuhTempo: jatuhTempo,
      catatan: null,
      pengingatH3: h3,
      pengingatH1: h1,
      pengingatH0: h0,
      createdAt: '2026-12-01T00:00:00Z',
      updatedAt: '2026-12-01T00:00:00Z',
      deletedAt: deleted ? '2026-12-02T00:00:00Z' : null,
      isDirty: true,
    ),
    payments: const [],
    totalBayar: 0,
    sisa: sisa,
    status: DebtStatus.aktif,
    progres: 0,
  );
}

void main() {
  group('NotificationInboxUtils', () {
    final now = DateTime(2026, 12, 19, 10, 0); // "hari ini" = 19 Des
    const settings = AppSettingsData(
      notificationsEnabled: true,
      reminderHour: 9,
      reminderMinute: 0,
      waTemplatePiutang: 'p',
      waTemplateHutang: 'h',
    );

    test('mengelompokkan hari ini/kemarin/sebelumnya/akan datang dalam jendela 7 hari',
        () {
      final items = [
        _item(id: 'today', jatuhTempo: '2026-12-19', h0: true), // H0 hari ini (19)
        _item(id: 'yday', jatuhTempo: '2026-12-18', h0: true), // H0 kemarin (18)
        _item(id: 'prev', jatuhTempo: '2026-12-18', h1: true), // H-1 = 17 (2 hari lalu)
        _item(id: 'soon', jatuhTempo: '2026-12-21', h1: true), // H-1 = 20 (besok)
        _item(id: 'far', jatuhTempo: '2027-01-05', h0: true), // > 7 hari, abaikan
      ];

      final result = NotificationInboxUtils.build(
        items: items,
        now: now,
        settings: settings,
      );

      expect(
        NotificationInboxUtils.byGroup(result, NotificationGroup.hariIni)
            .map((e) => e.debtId),
        ['today'],
      );
      expect(
        NotificationInboxUtils.byGroup(result, NotificationGroup.kemarin)
            .map((e) => e.debtId),
        ['yday'],
      );
      expect(
        NotificationInboxUtils.byGroup(result, NotificationGroup.sebelumnya7Hari)
            .map((e) => e.debtId),
        ['prev'],
      );
      expect(
        NotificationInboxUtils.byGroup(result, NotificationGroup.akanDatang7Hari)
            .map((e) => e.debtId),
        ['soon'],
      );
      expect(result.any((e) => e.debtId == 'far'), isFalse);
    });

    test('mengabaikan catatan terhapus/lunas/slot nonaktif dan hormati saklar mati',
        () {
      final base = [
        _item(id: 'del', jatuhTempo: '2026-12-19', h0: true, deleted: true),
        _item(id: 'lunas', jatuhTempo: '2026-12-19', h0: true, sisa: 0),
        _item(id: 'off', jatuhTempo: '2026-12-19', h0: false),
        _item(id: 'ok', jatuhTempo: '2026-12-19', h0: true),
      ];
      final r = NotificationInboxUtils.build(items: base, now: now, settings: settings);
      expect(r.map((e) => e.debtId), ['ok']);

      final off = NotificationInboxUtils.build(
        items: [_item(id: 'ok', jatuhTempo: '2026-12-19', h0: true)],
        now: now,
        settings: settings.copyWith(notificationsEnabled: false),
      );
      expect(off, isEmpty);
    });

    test('teks notifikasi memakai label/sisa/tanggal yang sama', () {
      final r = NotificationInboxUtils.build(
        items: [_item(id: 'x', jatuhTempo: '2026-12-20', h1: true)],
        now: now,
        settings: settings,
      );
      final it = r.single;
      expect(it.jenis, ReminderKind.h1);
      expect(it.judul, 'Pengingat kasbon (H-1)');
      expect(it.isi, contains('H-1 - Piutang: Orang x'));
      expect(it.isi, contains('sisa Rp 100.000'));
      expect(it.isi, contains('Jatuh tempo 20 Des 2026'));
    });
  });
}
