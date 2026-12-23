import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/timezone.dart' as tz;

import 'package:kasbon_mobile/core/backup/backup_repository.dart';
import 'package:kasbon_mobile/core/backup/backup_serializer.dart';
import 'package:kasbon_mobile/core/backup/backup_validator.dart';
import 'package:kasbon_mobile/core/database/app_database.dart';
import 'package:kasbon_mobile/core/database/daos/debt_dao.dart';
import 'package:kasbon_mobile/core/services/reminder_scheduler.dart';
import 'package:kasbon_mobile/core/settings/app_settings.dart';
import 'package:kasbon_mobile/core/settings/data/settings_repository.dart';
import 'package:kasbon_mobile/features/sync/data/sync_models.dart';
import 'package:kasbon_mobile/features/sync/data/sync_repository.dart';
import 'package:kasbon_mobile/features/sync/data/sync_service.dart';

import 'test_fakes.dart';

class _FakeScheduler implements ReminderSchedulerApi {
  int rescheduleCount = 0;

  @override
  Future<void> rescheduleDebt(String debtId, {tz.TZDateTime? now}) async {}

  @override
  Future<void> rescheduleAll({tz.TZDateTime? now}) async {
    rescheduleCount++;
  }
}

DebtRow _debtRow({
  String id = 'd1',
  String nama = 'Lama',
  String createdAt = '2026-12-01T00:00:00.000Z',
  String updatedAt = '2026-12-19T00:00:00.000Z',
  String? deletedAt,
  bool isDirty = false,
}) =>
    DebtRow(
      id: id,
      arah: 'piutang',
      nama: nama,
      nomorWa: null,
      nominalTotal: 100000,
      tanggalPinjam: '2026-12-01',
      jatuhTempo: '2026-12-20',
      catatan: null,
      pengingatH3: true,
      pengingatH1: true,
      pengingatH0: true,
      createdAt: createdAt,
      updatedAt: updatedAt,
      deletedAt: deletedAt,
      isDirty: isDirty,
    );

PaymentRow _paymentRow({
  String id = 'p1',
  String debtId = 'd1',
  String createdAt = '2026-12-18T00:00:00.000Z',
  String updatedAt = '2026-12-19T00:00:00.000Z',
  String? deletedAt,
  bool isDirty = false,
}) =>
    PaymentRow(
      id: id,
      debtId: debtId,
      nominal: 25000,
      tanggal: '2026-12-18',
      createdAt: createdAt,
      updatedAt: updatedAt,
      deletedAt: deletedAt,
      isDirty: isDirty,
    );

Map<String, dynamic> _backupJson() => {
      'backup_format_version': 1,
      'schema_version': 2,
      'exported_at': '2026-12-19T00:00:00.000Z',
      'debts': [
        {
          ...debtJson(id: 'd1', updatedAt: '2026-12-19T01:00:00.000Z'),
          'is_dirty': true,
        },
        {
          ...debtJson(id: 'd2', updatedAt: '2026-12-19T01:00:00.000Z'),
          'is_dirty': true,
        },
      ],
      'payments': [
        {
          ...paymentJson(id: 'p1', debtId: 'd1'),
          'is_dirty': true,
        },
      ],
      'settings': {
        'notifications_enabled': true,
        'reminder_hour': 8,
        'reminder_minute': 30,
        'wa_template_piutang': 'Halo {nama}',
        'wa_template_hutang': 'Halo saya',
      },
    };

void main() {
  late AppDatabase db;
  late SettingsRepository settings;
  late DriftSyncStore store;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    settings = SettingsRepository(db);
    store = DriftSyncStore(db, settings);
  });

  tearDown(() async {
    await db.close();
  });

  group('apply pull', () {
    test('payment datang sebelum debt (beda halaman) tetap tersimpan dalam satu transaksi',
        () async {
      final api = FakeSyncApi(
        onPull: (call) async {
          if (call.cursor == null) {
            return PullResponse(
              debts: const [],
              payments: [paymentJson(id: 'p2', debtId: 'd2')],
              nextCursor: 'c1',
              hasMore: true,
            );
          }
          return PullResponse(
            debts: [debtJson(id: 'd2', nama: 'Server')],
            payments: const [],
            nextCursor: 'c2',
            hasMore: false,
          );
        },
      );
      final events = <String>[];
      final engine = SyncEngine(
        store: store,
        api: api,
        getIdToken: () async => 'token',
        ensureProfile: () async => true,
        onPullApplied: () async => events.add('onPullApplied'),
      );

      final result = await engine.run();

      expect(result.ok, isTrue);
      expect(result.pulledPayments, 1);
      expect(result.pulledDebts, 1);
      expect(api.pullCalls.map((c) => c.cursor).toList(), [null, 'c1']);
      // Semua halaman diambil dulu, baru SATU apply, baru simpan kursor.
      expect(events, ['onPullApplied']);
      expect(await settings.get(), isA<AppSettingsData>());
      expect((await settings.get()).syncCursor, 'c2');
      final debts = await db.select(db.debts).get();
      final payments = await db.select(db.payments).get();
      expect(debts.single.id, 'd2');
      expect(debts.single.nama, 'Server');
      expect(payments.single.debtId, 'd2');
    });

    test('update debt tidak menghapus payments yang sudah ada', () async {
      await db.into(db.debts).insert(_debtRow().toCompanion(true));
      await db.into(db.payments).insert(_paymentRow().toCompanion(true));

      await store.applyPulledRows(
        debts: [
          debtJson(id: 'd1', nama: 'Diperbarui', updatedAt: '2026-12-20T00:00:00.000Z'),
        ],
        payments: const [],
      );

      final debts = await db.select(db.debts).get();
      final payments = await db.select(db.payments).get();
      expect(debts.single.nama, 'Diperbarui');
      expect(payments, hasLength(1));
      expect(payments.single.id, 'p1');
    });

    test('konflik: updated_at terbaru menang sebagai waktu (milidetik), bukan teks',
        () async {
      // 07:00+07:00 == 00:00Z. Secara teks '2026-12-19T00:00:00.001Z'
      // tampak lebih kecil, tapi 1 ms lebih baru.
      await db.into(db.debts).insert(
            _debtRow(
              nama: 'Lokal',
              updatedAt: '2026-12-19T07:00:00.000+07:00',
              isDirty: true,
            ).toCompanion(true),
          );
      await store.applyPulledRows(
        debts: [
          debtJson(
            nama: 'Server',
            updatedAt: '2026-12-19T00:00:00.001Z',
          ),
        ],
        payments: const [],
      );
      var saved = (await db.select(db.debts).get()).single;
      expect(saved.nama, 'Server');
      expect(saved.isDirty, isFalse);

      // Sebaliknya: lokal 500 ms lebih baru dari server.
      await (db.update(db.debts)..where((t) => t.id.equals('d1'))).write(
        _debtRow(
          nama: 'LokalBaru',
          updatedAt: '2026-12-19T00:00:00.500Z',
          isDirty: true,
        ).toCompanion(true),
      );
      await store.applyPulledRows(
        debts: [
          debtJson(
            id: 'd1',
            nama: 'ServerLama',
            updatedAt: '2026-12-19T00:00:00.499Z',
          ),
        ],
        payments: const [],
      );
      saved = (await db.select(db.debts).get()).single;
      expect(saved.nama, 'LokalBaru');
      expect(saved.isDirty, isTrue);
    });
  });

  test('dirty berubah di tengah kirim: clearDirtyIfUnchanged tidak menghapus flag',
      () async {
    await db.into(db.debts).insert(
          _debtRow(updatedAt: '2026-12-19T00:00:00.000Z', isDirty: true)
              .toCompanion(true),
        );
    final snapshot = await store.loadDirtySnapshot();
    expect(snapshot.debts.single.updatedAt, '2026-12-19T00:00:00.000Z');

    // Pengguna mengubah catatan saat pengiriman berlangsung.
    await DebtDao(db).softDeleteDebt('d1', '2026-12-19T00:00:02.000Z');

    await store.clearDirtyIfUnchanged(
      'debts',
      'd1',
      snapshot.debts.single.updatedAt,
    );

    final saved = (await db.select(db.debts).get()).single;
    expect(saved.isDirty, isTrue);
    expect(saved.updatedAt, '2026-12-19T00:00:02.000Z');
    expect(saved.deletedAt, '2026-12-19T00:00:02.000Z');
  });

  test('pemulihan cadangan menandai semua baris dirty & reset kursor, lalu sinkron',
      () async {
    await settings.setSyncCursor('c7');
    await settings.setSyncLastSuccessAt('2026-12-18T09:00:00.000Z');
    await settings.setSyncBlockedRows(
      encodeBlockedRows([
        const SyncBlockedEntry(
          entity: 'debts',
          id: 'd1',
          updatedAt: '2026-12-01T00:00:00.000Z',
          reason: 'not_allowed',
        ),
      ]),
    );
    await db.into(db.debts).insert(_debtRow().toCompanion(true));

    final parsed = BackupValidator.validate(_backupJson());
    expect(parsed.isValid, isTrue);
    final repo = BackupRepository(db, settings, _FakeScheduler());
    await repo.pulihkan(parsed.data!);

    final afterSettings = await settings.get();
    expect(afterSettings.syncCursor, isNull);
    expect(afterSettings.syncLastSuccessAt, isNull);
    expect(afterSettings.syncBlockedRows, isNull);
    expect((await db.select(db.debts).get()).every((r) => r.isDirty), isTrue);
    expect((await db.select(db.payments).get()).every((r) => r.isDirty), isTrue);

    final api = FakeSyncApi();
    final result = await SyncEngine(
      store: store,
      api: api,
      getIdToken: () async => 'token',
      ensureProfile: () async => true,
    ).run();

    expect(result.ok, isTrue);
    expect(api.pushCalls.single.debts.map((d) => d.id), ['d1', 'd2']);
    expect(api.pushCalls.single.payments.map((p) => p.id), ['p1']);
    expect((await db.select(db.debts).get()).every((r) => !r.isDirty), isTrue);
    expect((await db.select(db.payments).get()).every((r) => !r.isDirty), isTrue);
  });

  test('key sync tidak ikut cadangan dan tidak ditimpa applyFromBackup', () async {
    await settings.setOwnerUid('u1');
    await settings.setSyncCursor('c9');
    await settings.setSyncLastSuccessAt('2026-12-19T08:00:00.000Z');
    await settings.setSyncError(code: 'network', message: 'Gagal');
    await settings.setSyncBlockedRows(
      encodeBlockedRows([
        const SyncBlockedEntry(
          entity: 'debts',
          id: 'd1',
          updatedAt: '2026-12-19T00:00:00.000Z',
          reason: 'not_allowed',
        ),
      ]),
    );

    final before = await settings.get();
    final backup = BackupSerializer.build(
      await db.select(db.debts).get(),
      await db.select(db.payments).get(),
      before,
    );
    expect(backup.settings.toJson().keys, isNot(contains('sync_cursor')));
    expect(backup.settings.toJson().keys, isNot(contains('owner_uid')));

    await settings.applyFromBackup(
      const AppSettingsData(
        notificationsEnabled: false,
        reminderHour: 7,
        reminderMinute: 15,
        waTemplatePiutang: 'P',
        waTemplateHutang: 'H',
      ),
    );

    final after = await settings.get();
    expect(after.syncCursor, 'c9');
    expect(after.syncLastSuccessAt, '2026-12-19T08:00:00.000Z');
    expect(after.syncLastErrorCode, 'network');
    expect(after.syncLastErrorMessage, 'Gagal');
    expect(after.syncBlockedRows, before.syncBlockedRows);
    expect(after.ownerUid, 'u1');
    expect(after.notificationsEnabled, isFalse);
    expect(after.reminderHour, 7);
    expect(after.waTemplatePiutang, 'P');
  });

  test('Keluar: wipeLocalData menghapus catatan & state akun/sinkron, mempertahankan preferensi',
      () async {
    await db.into(db.debts).insert(_debtRow().toCompanion(true));
    await db.into(db.payments).insert(_paymentRow().toCompanion(true));
    await settings.setOwnerUid('u1');
    await settings.setOwnerEmail('a@b.c');
    await settings.setProfileSyncUid('u1');
    await settings.setSyncCursor('c9');
    await settings.setNotificationsEnabled(false);
    await settings.setReminderTime(hour: 7, minute: 15);
    await settings.setWaTemplatePiutang('P');

    await store.wipeLocalData();

    expect(await db.select(db.debts).get(), isEmpty);
    expect(await db.select(db.payments).get(), isEmpty);
    final after = await settings.get();
    expect(after.ownerUid, isNull);
    expect(after.ownerEmail, isNull);
    expect(after.profileSyncUid, isNull);
    expect(after.syncCursor, isNull);
    expect(after.syncLastSuccessAt, isNull);
    expect(after.syncLastErrorCode, isNull);
    expect(after.syncLastErrorMessage, isNull);
    expect(after.syncBlockedRows, isNull);
    expect(after.notificationsEnabled, isFalse);
    expect(after.reminderHour, 7);
    expect(after.reminderMinute, 15);
    expect(after.waTemplatePiutang, 'P');
  });

  group('koreksi timestamp masa depan sebelum push', () {
    String futureIso(Duration ahead) =>
        DateTime.now().toUtc().add(ahead).toIso8601String();

    bool withinTolerance(String? iso) {
      if (iso == null) return true;
      final limit = DateTime.now().toUtc().millisecondsSinceEpoch +
          5 * 60 * 1000 +
          2000;
      return parseTimestampMs(iso) <= limit;
    }

    test('baris dirty bertanggal >5 menit di depan dikoreksi di DB lalu diterima',
        () async {
      final farFuture = futureIso(const Duration(minutes: 30));
      final past = futureIso(const Duration(hours: -1));
      await db.into(db.debts).insert(
            _debtRow(
              id: 'd-future',
              createdAt: farFuture,
              updatedAt: farFuture,
              isDirty: true,
            ).toCompanion(true),
          );
      await db.into(db.debts).insert(
            _debtRow(
              id: 'd-created-only',
              createdAt: farFuture,
              updatedAt: past,
              isDirty: true,
            ).toCompanion(true),
          );
      await db.into(db.payments).insert(
            _paymentRow(
              id: 'p-future',
              debtId: 'd-future',
              createdAt: farFuture,
              updatedAt: farFuture,
              deletedAt: farFuture,
              isDirty: true,
            ).toCompanion(true),
          );

      final api = FakeSyncApi(
        onPush: (call) async {
          for (final d in call.debts) {
            expect(withinTolerance(d.createdAt), isTrue);
            expect(withinTolerance(d.updatedAt), isTrue);
            expect(withinTolerance(d.deletedAt), isTrue);
            expect(
              parseTimestampMs(d.createdAt) <= parseTimestampMs(d.updatedAt),
              isTrue,
            );
          }
          for (final p in call.payments) {
            expect(withinTolerance(p.createdAt), isTrue);
            expect(withinTolerance(p.updatedAt), isTrue);
            expect(withinTolerance(p.deletedAt), isTrue);
            expect(
              parseTimestampMs(p.createdAt) <= parseTimestampMs(p.updatedAt),
              isTrue,
            );
          }
          return PushResponse(
            acceptedDebts: [for (final d in call.debts) d.id],
            acceptedPayments: [for (final p in call.payments) p.id],
            skipped: const [],
            rejected: const [],
          );
        },
      );
      final result = await SyncEngine(
        store: store,
        api: api,
        getIdToken: () async => 'token',
        ensureProfile: () async => true,
      ).run();

      expect(result.ok, isTrue);
      expect(result.errorCode, isNull);
      expect(api.pushCalls, hasLength(1));
      expect((await db.select(db.debts).get()).every((r) => !r.isDirty), isTrue);
      expect((await db.select(db.payments).get()).every((r) => !r.isDirty), isTrue);
      final debts = {for (final r in await db.select(db.debts).get()) r.id: r};
      expect(withinTolerance(debts['d-future']!.createdAt), isTrue);
      expect(withinTolerance(debts['d-future']!.updatedAt), isTrue);
      expect(debts['d-created-only']!.updatedAt,
          debts['d-created-only']!.createdAt);
      expect(
        parseTimestampMs(debts['d-created-only']!.createdAt) <=
            parseTimestampMs(debts['d-created-only']!.updatedAt),
        isTrue,
      );
      final payment = (await db.select(db.payments).get()).single;
      expect(withinTolerance(payment.deletedAt), isTrue);
    });

    test('baris normal dan baris bersih tidak diubah', () async {
      final normalCreated = futureIso(const Duration(hours: -1));
      final normalUpdated = futureIso(const Duration(minutes: 2));
      final farFuture = futureIso(const Duration(minutes: 30));
      await db.into(db.debts).insert(
            _debtRow(
              id: 'd-normal',
              createdAt: normalCreated,
              updatedAt: normalUpdated,
              isDirty: true,
            ).toCompanion(true),
          );
      await db.into(db.debts).insert(
            _debtRow(
              id: 'd-clean',
              createdAt: farFuture,
              updatedAt: farFuture,
              isDirty: false,
            ).toCompanion(true),
          );
      await db.into(db.payments).insert(
            _paymentRow(
              id: 'p-normal',
              debtId: 'd-normal',
              createdAt: normalCreated,
              updatedAt: normalCreated,
              isDirty: true,
            ).toCompanion(true),
          );
      await db.into(db.payments).insert(
            _paymentRow(
              id: 'p-clean',
              debtId: 'd-clean',
              createdAt: farFuture,
              updatedAt: farFuture,
              isDirty: false,
            ).toCompanion(true),
          );

      final api = FakeSyncApi();
      final result = await SyncEngine(
        store: store,
        api: api,
        getIdToken: () async => 'token',
        ensureProfile: () async => true,
      ).run();

      expect(result.ok, isTrue);
      final sentDebt = api.pushCalls.single.debts.single;
      expect(sentDebt.id, 'd-normal');
      expect(sentDebt.createdAt, normalCreated);
      expect(sentDebt.updatedAt, normalUpdated);
      final sentPayment = api.pushCalls.single.payments.single;
      expect(sentPayment.id, 'p-normal');
      expect(sentPayment.createdAt, normalCreated);
      expect(sentPayment.updatedAt, normalCreated);

      final debts = {for (final r in await db.select(db.debts).get()) r.id: r};
      expect(debts['d-normal']!.createdAt, normalCreated);
      expect(debts['d-normal']!.updatedAt, normalUpdated);
      expect(debts['d-normal']!.isDirty, isFalse);
      expect(debts['d-clean']!.createdAt, farFuture);
      expect(debts['d-clean']!.updatedAt, farFuture);
      expect(debts['d-clean']!.isDirty, isFalse);
      final payments = {
        for (final r in await db.select(db.payments).get()) r.id: r,
      };
      expect(payments['p-normal']!.createdAt, normalCreated);
      expect(payments['p-normal']!.updatedAt, normalCreated);
      expect(payments['p-normal']!.isDirty, isFalse);
      expect(payments['p-clean']!.createdAt, farFuture);
      expect(payments['p-clean']!.updatedAt, farFuture);
      expect(payments['p-clean']!.isDirty, isFalse);
    });
  });
}
