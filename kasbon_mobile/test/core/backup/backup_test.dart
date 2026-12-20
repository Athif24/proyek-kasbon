import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/timezone.dart' as tz;

import 'package:kasbon_mobile/core/backup/backup_merge.dart';
import 'package:kasbon_mobile/core/backup/backup_models.dart';
import 'package:kasbon_mobile/core/backup/backup_repository.dart';
import 'package:kasbon_mobile/core/backup/backup_serializer.dart';
import 'package:kasbon_mobile/core/backup/backup_validator.dart';
import 'package:kasbon_mobile/core/database/app_database.dart';
import 'package:kasbon_mobile/core/services/reminder_scheduler.dart';
import 'package:kasbon_mobile/core/settings/data/settings_repository.dart';

class _FakeScheduler implements ReminderSchedulerApi {
  int rescheduleCount = 0;

  @override
  Future<void> rescheduleDebt(String debtId, {tz.TZDateTime? now}) async {}

  @override
  Future<void> rescheduleAll({tz.TZDateTime? now}) async {
    rescheduleCount++;
  }
}

Map<String, dynamic> _deut({
  String id = 'd1',
  String updatedAt = '2026-12-19T00:00:00.000Z',
  String? deletedAt,
  int nominal = 100000,
  String nama = 'Budi',
  String? nomorWa = '6281234567890',
  String? catatan,
  String createdAt = '2026-12-01T00:00:00.000Z',
}) =>
    {
      'id': id,
      'arah': 'piutang',
      'nama': nama,
      'nomor_wa': nomorWa,
      'nominal_total': nominal,
      'tanggal_pinjam': '2026-12-01',
      'jatuh_tempo': '2026-12-20',
      'catatan': catatan,
      'pengingat_h3': true,
      'pengingat_h1': true,
      'pengingat_h0': true,
      'created_at': createdAt,
      'updated_at': updatedAt,
      'deleted_at': deletedAt,
      'is_dirty': true,
    };

Map<String, dynamic> _bayar({
  String id = 'p1',
  String debtId = 'd1',
  String updatedAt = '2026-12-19T00:00:00.000Z',
  int nominal = 25000,
  String? deletedAt,
  String createdAt = '2026-12-18T00:00:00.000Z',
}) =>
    {
      'id': id,
      'debt_id': debtId,
      'nominal': nominal,
      'tanggal': '2026-12-18',
      'created_at': createdAt,
      'updated_at': updatedAt,
      'deleted_at': deletedAt,
      'is_dirty': true,
    };

Map<String, dynamic> _json({
  Object? debts,
  Object? payments,
  int format = 1,
  Object? settings,
  String exportedAt = '2026-12-19T00:00:00.000Z',
}) =>
    {
      'backup_format_version': format,
      'schema_version': 2,
      'exported_at': exportedAt,
      'debts': debts ?? [_deut()],
      'payments': payments ?? [_bayar()],
      'settings': settings ?? {
        'notifications_enabled': true,
        'reminder_hour': 8,
        'reminder_minute': 30,
        'wa_template_piutang': 'Halo {nama}',
        'wa_template_hutang': 'Halo saya',
      },
    };

DebtRow _row({
  String id = 'd1',
  String updatedAt = '2026-12-18T00:00:00.000Z',
  String? deletedAt,
}) =>
    DebtRow(
      id: id,
      arah: 'piutang',
      nama: 'Lama',
      nomorWa: null,
      nominalTotal: 100000,
      tanggalPinjam: '2026-12-01',
      jatuhTempo: '2026-12-20',
      catatan: null,
      pengingatH3: true,
      pengingatH1: true,
      pengingatH0: true,
      createdAt: '2026-12-01T00:00:00.000Z',
      updatedAt: updatedAt,
      deletedAt: deletedAt,
      isDirty: false,
    );

void main() {
  group('serialisasi', () {
    test('round-trip JSON mempertahankan semua baris termasuk soft delete', () {
      final data = BackupData(
        backupFormatVersion: BackupFormat.current,
        schemaVersion: 2,
        exportedAt: '2026-12-19T00:00:00.000Z',
        debts: [_deut(deletedAt: '2026-12-18T00:00:00.000Z'), _deut(id: 'd2')],
        payments: [_bayar()],
        settings: const BackupSettings(
          notificationsEnabled: false,
          reminderHour: 7,
          reminderMinute: 15,
          waTemplatePiutang: 'P',
          waTemplateHutang: 'H',
        ),
      );

      final result = BackupValidator.fromRaw(jsonEncode(data.toJson()));
      expect(result.error, isNull);
      expect(result.data?.debts.length, 2);
      expect(result.data?.debts.first['deleted_at'], '2026-12-18T00:00:00.000Z');
      expect(result.data?.payments.length, 1);
      expect(result.data?.settings.reminderMinute, 15);
    });

    test('nama berkas memakai waktu Asia/Jakarta', () {
      expect(
        BackupSerializer.fileName(
          nowJakarta: DateTime(2026, 12, 19, 9, 5),
        ),
        'kasbon-backup-20261219-0905.json',
      );
    });
  });

  group('validasi ketat', () {
    test('menolak JSON rusak', () {
      final result = BackupValidator.fromRaw('{bukan json');
      expect(result.isValid, isFalse);
      expect(result.error, contains('JSON'));
    });

    test('menolak versi format tak dikenal', () {
      final result = BackupValidator.validate(_json(format: 99));
      expect(result.error, contains('Versi format'));
    });

    test('menolak nominal negatif', () {
      final result = BackupValidator.validate(_json(
        debts: [_deut(nominal: -1)],
        payments: [],
      ));
      expect(result.error, contains('>= 0'));
    });

    test('menolak pembayaran yatim', () {
      final result = BackupValidator.validate(_json(
        debts: [_deut()],
        payments: [_bayar(debtId: 'tidak-ada')],
      ));
      expect(result.error, contains('merujuk catatan'));
    });

    test('menolak id duplikat', () {
      final result = BackupValidator.validate(_json(
        debts: [_deut(), _deut()],
      ));
      expect(result.error, contains('duplikat'));
    });

    test('menolak exported_at bukan ISO-8601', () {
      final result = BackupValidator.validate(_json(exportedAt: 'bukan-tanggal'));
      expect(result.error, contains('exported_at'));
    });

    test('menolak created_at catatan bukan ISO-8601', () {
      final result = BackupValidator.validate(_json(
        debts: [_deut(createdAt: '2026-12-01')],
      ));
      expect(result.error, contains('created_at'));
    });

    test('menolak updated_at catatan bukan ISO-8601', () {
      final result = BackupValidator.validate(_json(
        debts: [_deut(updatedAt: 'kemarin')],
      ));
      expect(result.error, contains('updated_at'));
    });

    test('menolak deleted_at catatan bukan ISO-8601', () {
      final result = BackupValidator.validate(_json(
        debts: [_deut(deletedAt: '2026-12-01')],
      ));
      expect(result.error, contains('deleted_at'));
    });

    test('menolak created_at pembayaran bukan ISO-8601', () {
      final result = BackupValidator.validate(_json(
        payments: [_bayar(createdAt: '2026-12-05')],
      ));
      expect(result.error, contains('created_at'));
    });

    test('menolak deleted_at pembayaran bukan ISO-8601', () {
      final result = BackupValidator.validate(_json(
        payments: [_bayar(deletedAt: 'hapus')],
      ));
      expect(result.error, contains('deleted_at'));
    });

    test('menolak id catatan kosong', () {
      final result = BackupValidator.validate(_json(
        debts: [_deut(id: '')],
      ));
      expect(result.error, contains('id catatan'));
    });

    test('menolak id pembayaran kosong', () {
      final result = BackupValidator.validate(_json(
        payments: [_bayar(id: '')],
      ));
      expect(result.error, contains('id pembayaran'));
    });

    test('menolak nama lebih dari 100 karakter', () {
      final result = BackupValidator.validate(_json(
        debts: [_deut(nama: 'A' * 101)],
      ));
      expect(result.error, contains('Nama catatan terlalu panjang'));
    });

    test('menolak catatan lebih dari 1000 karakter', () {
      final result = BackupValidator.validate(_json(
        debts: [_deut(catatan: 'x' * 1001)],
      ));
      expect(result.error, contains('Catatan terlalu panjang'));
    });

    test('menolak nomor WA lebih dari 20 karakter', () {
      final result = BackupValidator.validate(_json(
        debts: [_deut(nomorWa: '0' * 21)],
      ));
      expect(result.error, contains('Nomor WhatsApp terlalu panjang'));
    });

    test('menolak berkas lebih dari 10 MB', () {
      final result = BackupValidator.validateSize(
        BackupValidator.maxFileBytes + 1,
      );
      expect(result, isNotNull);
      expect(result!.error, contains('10 MB'));
    });

    test('berkas ditolak tidak mengubah database', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      await db.into(db.debts).insert(_row().toCompanion(true));
      final sebelum = await db.select(db.debts).get();

      final result = BackupValidator.validate(
        _json(debts: [_deut(createdAt: '2026-12-01')]),
      );
      expect(result.isValid, isFalse);

      // UI berhenti di validasi; repo.pulihkan tidak dipanggil.
      final sesudah = await db.select(db.debts).get();
      expect(sesudah, hasLength(sebelum.length));
      expect(sesudah.single.nama, sebelum.single.nama);
    });
  });

  group('logika gabung murni', () {
    test('tambah, lebih baru menang, lebih lama dilewati', () {
      final existing = {
        'd1': _row(updatedAt: '2026-12-18T00:00:00.000Z'),
        'd3': _row(id: 'd3', updatedAt: '2026-12-20T00:00:00.000Z'),
      };
      final result = BackupMerge.debts(
        [
          _deut(id: 'd1', updatedAt: '2026-12-19T00:00:00.000Z'),
          _deut(id: 'd2', updatedAt: '2026-12-19T00:00:00.000Z'),
          _deut(id: 'd3', updatedAt: '2026-12-19T00:00:00.000Z'),
        ],
        existing,
      );
      expect(
        result.map((e) => e.action).toList(),
        [
          MergeAction.perbarui,
          MergeAction.tambah,
          MergeAction.lewati,
        ],
      );
      expect(result.first.companion.isDirty.value, isTrue);
    });

    test('soft delete ikut terbawa', () {
      final result = BackupMerge.debts(
        [_deut(deletedAt: '2026-12-19T01:00:00.000Z')],
        <String, DebtRow>{},
      );
      expect(result.single.companion.deletedAt.value,
          '2026-12-19T01:00:00.000Z');
      expect(result.single.companion.isDirty.value, isTrue);
    });

    test('pembayaran lebih baru menang', () {
      final existing = {
        'p1': PaymentRow(
          id: 'p1',
          debtId: 'd1',
          nominal: 25000,
          tanggal: '2026-12-18',
          createdAt: '2026-12-18T00:00:00.000Z',
          updatedAt: '2026-12-20T00:00:00.000Z',
          isDirty: false,
        ),
      };
      final result = BackupMerge.payments([_bayar()], existing);
      expect(result.single.action, MergeAction.lewati);
    });
  });

  test('pulihkan menulis dalam satu transaksi dan menerapkan settings', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final settingsRepo = SettingsRepository(db);
    final scheduler = _FakeScheduler();
    final repo = BackupRepository(db, settingsRepo, scheduler);

    await db.into(db.debts).insert(_row().toCompanion(true));

    final parsed = BackupValidator.validate(
      _json(
        debts: [
          _deut(id: 'd1', updatedAt: '2026-12-19T00:00:00.000Z'),
          _deut(id: 'd2'),
        ],
        payments: [_bayar(id: 'p1'), _bayar(id: 'p2', debtId: 'd2')],
      ),
    );
    expect(parsed.isValid, isTrue);

    final result = await repo.pulihkan(parsed.data!);

    final debts = await db.select(db.debts).get();
    final payments = await db.select(db.payments).get();
    final settings = await settingsRepo.get();

    expect(debts.length, 2);
    expect(debts.firstWhere((e) => e.id == 'd1').nama, 'Budi');
    expect(debts.firstWhere((e) => e.id == 'd1').isDirty, isTrue);
    expect(payments.length, 2);
    expect(payments.every((e) => e.isDirty), isTrue);
    expect(settings.reminderHour, 8);
    expect(settings.reminderMinute, 30);
    expect(scheduler.rescheduleCount, 1);
    expect(result.debts.added, 1);
    expect(result.debts.updated, 1);
    expect(result.payments.added, 2);
  });
}
