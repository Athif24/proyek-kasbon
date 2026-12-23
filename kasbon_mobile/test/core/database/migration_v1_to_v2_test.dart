import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
// ignore: depend_on_referenced_packages
import 'package:sqlite3/sqlite3.dart';

import 'package:kasbon_mobile/core/database/app_database.dart';
import 'package:kasbon_mobile/core/settings/data/settings_repository.dart';
import 'package:kasbon_mobile/features/sync/data/sync_repository.dart';
import 'package:kasbon_mobile/features/sync/data/sync_service.dart';
import '../../features/sync/test_fakes.dart';

void main() {
  group('Migrasi database', () {
    test('install baru (v2) membuat semua tabel termasuk app_settings', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);

      // Tulis dan baca app_settings (membuktikan tabel ada)
      await db.into(db.appSettings).insert(
            AppSettingsCompanion.insert(
              key: 'k',
              value: 'v',
              updatedAt: '2026-01-01T00:00:00Z',
            ),
          );
      final rows = await db.select(db.appSettings).get();
      expect(rows.length, 1);
      expect(rows.single.value, 'v');

      // Tabel debts/payments juga ada (insert/select tidak error)
      final debts = await db.select(db.debts).get();
      final payments = await db.select(db.payments).get();
      expect(debts, isEmpty);
      expect(payments, isEmpty);
    });

    test('upgrade dari v1 ke v2 membuat app_settings dan data lama tetap utuh',
        () async {
      // Gunakan file sqlite nyata agar reopen sebagai v2 terverifikasi.
      final dir = Directory.systemTemp.createTempSync('kasbon_db_test');
      addTearDown(() => dir.deleteSync(recursive: true));
      final file = File('${dir.path}/kasbon.db');

      // Simulasikan DB v1: skema sama dengan v1 Drift (tanpa app_settings).
      final raw = sqlite3.open(file.path);
      raw.execute('PRAGMA user_version = 1');
      raw.execute('''
CREATE TABLE debts (
  id TEXT NOT NULL PRIMARY KEY,
  arah TEXT NOT NULL,
  nama TEXT NOT NULL,
  nomor_wa TEXT,
  nominal_total INTEGER NOT NULL,
  tanggal_pinjam TEXT NOT NULL,
  jatuh_tempo TEXT NOT NULL,
  catatan TEXT,
  pengingat_h3 INTEGER NOT NULL DEFAULT 0,
  pengingat_h1 INTEGER NOT NULL DEFAULT 0,
  pengingat_h0 INTEGER NOT NULL DEFAULT 0,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL,
  deleted_at TEXT,
  is_dirty INTEGER NOT NULL DEFAULT 1
)
''');
      raw.execute('''
CREATE TABLE payments (
  id TEXT NOT NULL PRIMARY KEY,
  debt_id TEXT NOT NULL,
  nominal INTEGER NOT NULL,
  tanggal TEXT NOT NULL,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL,
  deleted_at TEXT,
  is_dirty INTEGER NOT NULL DEFAULT 1
)
''');
      raw.execute("""
INSERT INTO debts (id, arah, nama, nomor_wa, nominal_total, tanggal_pinjam, jatuh_tempo, catatan,
 pengingat_h3, pengingat_h1, pengingat_h0, created_at, updated_at, deleted_at, is_dirty)
VALUES ('d1','piutang','Budi','0812',100000,'2026-12-01','2026-12-20',NULL,1,1,1,'2026-12-01T00:00:00Z','2026-12-01T00:00:00Z',NULL,1)
""");
      raw.execute("""
INSERT INTO payments (id, debt_id, nominal, tanggal, created_at, updated_at, deleted_at, is_dirty)
VALUES ('p1','d1',50000,'2026-12-10','2026-12-10T00:00:00Z','2026-12-10T00:00:00Z',NULL,1)
""");
      raw.close();

      // Buka dengan AppDatabase v2 -> migrasi harus jalan.
      final db = AppDatabase(NativeDatabase(file));
      addTearDown(db.close);

      final debts = await db.select(db.debts).get();
      final payments = await db.select(db.payments).get();
      expect(debts.length, 1);
      expect(debts.single.nama, 'Budi');
      expect(debts.single.nominalTotal, 100000);
      expect(payments.length, 1);
      expect(payments.single.nominal, 50000);
      expect(payments.single.debtId, 'd1');

      // Tabel app_settings ada dan bisa dipakai.
      await db.into(db.appSettings).insert(
            AppSettingsCompanion.insert(
              key: 'notifications_enabled',
              value: 'true',
              updatedAt: '2026-12-01T00:00:00Z',
            ),
          );
      final settings = await db.select(db.appSettings).get();
      expect(settings.single.key, 'notifications_enabled');
    });

    test('setelah upgrade v1 -> v2, data lama dirty ikut tersinkron & key sync tersimpan',
        () async {
      final dir = Directory.systemTemp.createTempSync('kasbon_db_sync_test');
      addTearDown(() => dir.deleteSync(recursive: true));
      final file = File('${dir.path}/kasbon.db');

      final raw = sqlite3.open(file.path);
      raw.execute('PRAGMA user_version = 1');
      raw.execute('''
CREATE TABLE debts (
  id TEXT NOT NULL PRIMARY KEY, arah TEXT NOT NULL, nama TEXT NOT NULL,
  nomor_wa TEXT, nominal_total INTEGER NOT NULL, tanggal_pinjam TEXT NOT NULL,
  jatuh_tempo TEXT NOT NULL, catatan TEXT, pengingat_h3 INTEGER NOT NULL DEFAULT 0,
  pengingat_h1 INTEGER NOT NULL DEFAULT 0, pengingat_h0 INTEGER NOT NULL DEFAULT 0,
  created_at TEXT NOT NULL, updated_at TEXT NOT NULL, deleted_at TEXT,
  is_dirty INTEGER NOT NULL DEFAULT 1
)
''');
      raw.execute('''
CREATE TABLE payments (
  id TEXT NOT NULL PRIMARY KEY, debt_id TEXT NOT NULL, nominal INTEGER NOT NULL,
  tanggal TEXT NOT NULL, created_at TEXT NOT NULL, updated_at TEXT NOT NULL,
  deleted_at TEXT, is_dirty INTEGER NOT NULL DEFAULT 1
)
''');
      raw.execute("""
INSERT INTO debts (id, arah, nama, nomor_wa, nominal_total, tanggal_pinjam, jatuh_tempo, catatan,
 pengingat_h3, pengingat_h1, pengingat_h0, created_at, updated_at, deleted_at, is_dirty)
VALUES ('d1','piutang','Budi',NULL,100000,'2026-12-01','2026-12-20',NULL,1,1,1,
 '2026-12-01T00:00:00Z','2026-12-01T00:00:00Z',NULL,1)
""");
      raw.execute("""
INSERT INTO payments (id, debt_id, nominal, tanggal, created_at, updated_at, deleted_at, is_dirty)
VALUES ('p1','d1',50000,'2026-12-10','2026-12-10T00:00:00Z','2026-12-10T00:00:00Z',NULL,1)
""");
      raw.close();

      final db = AppDatabase(NativeDatabase(file));
      addTearDown(db.close);
      final settings = SettingsRepository(db);
      final store = DriftSyncStore(db, settings);
      final api = FakeSyncApi();

      final result = await SyncEngine(
        store: store,
        api: api,
        getIdToken: () async => 'token',
        ensureProfile: () async => true,
      ).run();

      expect(result.ok, isTrue);
      expect(api.pushCalls.single.debts.map((d) => d.id), ['d1']);
      expect(api.pushCalls.single.payments.map((p) => p.id), ['p1']);
      expect((await settings.get()).syncLastSuccessAt, isNotNull);
    });
  });
}
