import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'package:kasbon_mobile/core/database/app_database.dart';
import 'package:kasbon_mobile/core/services/notification_api.dart';
import 'package:kasbon_mobile/core/services/reminder_scheduler.dart';
import 'package:kasbon_mobile/features/debts/data/debt_repository.dart';
import 'package:kasbon_mobile/features/debts/data/payment_repository.dart';
import 'package:kasbon_mobile/models/debt_input.dart';
import 'package:kasbon_mobile/models/enums/debt_direction.dart';
import 'package:kasbon_mobile/models/enums/reminder_kind.dart';
import 'package:kasbon_mobile/models/reminder_jadwal.dart';

class RecordingNotificationApi implements NotificationApi {
  @override
  final ValueNotifier<String?> tapPayload = ValueNotifier<String?>(null);

  final List<ReminderJadwal> scheduled = [];
  final List<int> canceledIds = [];
  final List<String> canceledDebts = [];
  int cancelAllCount = 0;

  @override
  Future<void> initialize() async {}

  @override
  Future<bool?> requestNotificationsPermissionOnce() async => true;

  @override
  Future<void> schedule(ReminderJadwal jadwal) async {
    scheduled.add(jadwal);
  }

  @override
  Future<void> cancelDebt(String debtId) async {
    canceledDebts.add(debtId);
  }

  @override
  Future<void> cancel(int notificationId) async {
    canceledIds.add(notificationId);
  }

  @override
  Future<void> cancelAll() async {
    cancelAllCount++;
  }

  @override
  Future<void> ujiNotifikasi() async {}
}

void main() {
  tzdata.initializeTimeZones();
  final lokasi = tz.getLocation('Asia/Jakarta');

  group('ReminderScheduler', () {
    late AppDatabase db;
    late DebtRepository repo;
    late RecordingNotificationApi api;
    late ReminderScheduler scheduler;

    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
      repo = DebtRepository(db, PaymentRepository(db));
      api = RecordingNotificationApi();
      scheduler = ReminderScheduler(repo, api);
    });

    tearDown(() async {
      await db.close();
    });

    test(
      'rescheduleAll tidak cancelAll dan tidak membatalkan slot H-1 yang sudah lewat',
      () async {
        final now = tz.TZDateTime(lokasi, 2026, 12, 19, 9, 5);

        final idA = await repo.addDebt(
          DebtInput(
            arah: DebtDirection.piutang,
            nama: 'A',
            nomorWa: '',
            nominalTotal: 10000,
            tanggalPinjam: DateTime(2026, 12, 1),
            jatuhTempo: DateTime(2026, 12, 20),
            catatan: '',
            pengingatH3: false,
            pengingatH1: true, // H-1 = 19 Des 09.00, sudah lewat saat now
            pengingatH0: true, // H0  = 20 Des 09.00, masih masa depan
          ),
        );
        final idB = await repo.addDebt(
          DebtInput(
            arah: DebtDirection.hutangSaya,
            nama: 'B',
            nomorWa: '',
            nominalTotal: 20000,
            tanggalPinjam: DateTime(2026, 12, 1),
            jatuhTempo: DateTime(2026, 12, 20),
            catatan: '',
            pengingatH3: false,
            pengingatH1: true, // sudah lewat
            pengingatH0: true, // masa depan
          ),
        );

        await scheduler.rescheduleAll(now: now);

        expect(api.cancelAllCount, 0);
        expect(api.canceledDebts, isEmpty);

        // Slot masa depan dijadwalkan.
        expect(
          api.scheduled.map((j) => j.notificationId),
          containsAll(<int>[
            notificationId(idA, ReminderKind.h0),
            notificationId(idB, ReminderKind.h0),
          ]),
        );

        // Slot yang aktif tapi sudah lewat tidak boleh dibatalkan.
        expect(api.canceledIds, isNot(contains(notificationId(idA, ReminderKind.h1))));
        expect(api.canceledIds, isNot(contains(notificationId(idB, ReminderKind.h1))));

        // Slot yang dimatikan memang dibatalkan.
        expect(api.canceledIds, contains(notificationId(idA, ReminderKind.h3)));
        expect(api.canceledIds, contains(notificationId(idB, ReminderKind.h3)));
      },
    );

    test('rescheduleDebt membatalkan slot yang dimatikan, bukan yang sudah lewat',
        () async {
      final now = tz.TZDateTime(lokasi, 2026, 12, 19, 9, 5);
      final id = await repo.addDebt(
        DebtInput(
          arah: DebtDirection.piutang,
          nama: 'C',
          nomorWa: '',
          nominalTotal: 10000,
          tanggalPinjam: DateTime(2026, 12, 1),
          jatuhTempo: DateTime(2026, 12, 20),
          catatan: '',
          pengingatH3: false,
          pengingatH1: true, // sudah lewat
          pengingatH0: true, // masa depan
        ),
      );

      await scheduler.rescheduleDebt(id, now: now);

      expect(api.cancelAllCount, 0);
      expect(api.canceledDebts, isEmpty);
      expect(api.scheduled.map((j) => j.jenis), contains(ReminderKind.h0));
      expect(api.canceledIds, isNot(contains(notificationId(id, ReminderKind.h1))));
      expect(api.canceledIds, contains(notificationId(id, ReminderKind.h3)));
    });
  });
}
