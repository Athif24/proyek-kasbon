import 'dart:async';
import 'dart:convert';

import 'package:drift/native.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:kasbon_mobile/core/database/app_database.dart';
import 'package:kasbon_mobile/core/settings/data/settings_repository.dart';
import 'package:kasbon_mobile/features/auth/data/auth_api.dart';
import 'package:kasbon_mobile/features/auth/data/profile_sync_api.dart';
import 'package:kasbon_mobile/features/auth/data/profile_sync_service.dart';
import 'package:kasbon_mobile/features/sync/data/sync_models.dart';
import 'package:kasbon_mobile/features/sync/data/sync_repository.dart';
import 'package:kasbon_mobile/features/sync/data/sync_service.dart';
import 'package:kasbon_mobile/features/sync/providers/sync_provider.dart';

import 'test_fakes.dart';

void main() {
  SyncController controller({
    required SyncEngine engine,
    required SyncStore store,
    required SettingsRepository settings,
    Duration debounce = const Duration(milliseconds: 20),
  }) =>
      SyncController(
        engine: engine,
        store: store,
        settings: settings,
        isOwnerAllowed: () => true,
        debounceDuration: debounce,
      );

  SyncEngine engineFor(SyncStore store, FakeSyncApi api) => SyncEngine(
        store: store,
        api: api,
        getIdToken: () async => 'token',
        ensureProfile: () async => true,
      );

  test('debounce tableUpdates hanya menjalankan sinkron bila ada baris dirty',
      () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final settings = SettingsRepository(db);
    final store = FakeSyncStore();
    final api = FakeSyncApi();
    final c = controller(
      engine: engineFor(store, api),
      store: store,
      settings: settings,
    );

    c.scheduleOnDataChange();
    await Future<void>.delayed(const Duration(milliseconds: 60));
    expect(api.pushCalls, isEmpty);

    store.addDebt(fakeDebt());
    c.scheduleOnDataChange();
    c.scheduleOnDataChange();
    c.scheduleOnDataChange();
    await Future<void>.delayed(const Duration(milliseconds: 60));
    expect(api.pushCalls.length, 1);
    expect(store.debts, isEmpty);
  });

  test('Keluar saat sinkron berjalan: pemicu dihentikan dan run aktif ditunggu',
      () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final settings = SettingsRepository(db);
    final store = FakeSyncStore(debts: [fakeDebt()]);
    final gate = Completer<PushResponse>();
    final events = <String>[];
    final api = FakeSyncApi(
      onPush: (call) async {
        events.add('push-start');
        final response = await gate.future;
        events.add('push-end');
        return response;
      },
    );
    final c = controller(
      engine: engineFor(store, api),
      store: store,
      settings: settings,
    );

    final activeRun = c.triggerNow();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(events, ['push-start']);

    var prepareDone = false;
    final prepare = c.prepareForLogout().then((_) {
      prepareDone = true;
      events.add('prepare-end');
    });

    // Selama sinkron aktif, Keluar belum boleh menghapus data lokal.
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(prepareDone, isFalse);
    expect(store.wipeCount, 0);

    gate.complete(
      const PushResponse(
        acceptedDebts: ['d1'],
        acceptedPayments: [],
        skipped: [],
        rejected: [],
      ),
    );
    await Future.wait([activeRun, prepare]);

    expect(prepareDone, isTrue);
    expect(events, ['push-start', 'push-end', 'prepare-end']);
    expect(store.debts, isEmpty);
    expect(c.isPaused, isTrue);

    // Pemicu biasa tidak lagi jalan; hanya sinkron terakhir Keluar yang diizinkan.
    final blocked = await c.triggerNow();
    expect(blocked.ok, isFalse);
    expect(blocked.errorCode, 'paused');

    final finalRun = await c.runFinalSync();
    expect(finalRun.ok, isTrue);
  });

  test('logoutNeedsWarning membedakan sukses bersih, belum terkirim, dan gagal', () {
    expect(
      logoutNeedsWarning(
        const SyncRunOutcome(ok: true, hasUnsent: false, pendingCount: 0, blockedCount: 0),
      ),
      isFalse,
    );
    expect(
      logoutNeedsWarning(
        const SyncRunOutcome(ok: true, hasUnsent: true, pendingCount: 2, blockedCount: 2),
      ),
      isTrue,
    );
    expect(
      logoutNeedsWarning(
        const SyncRunOutcome(
          ok: false,
          hasUnsent: false,
          pendingCount: 0,
          blockedCount: 0,
          errorCode: 'network',
        ),
      ),
      isTrue,
    );
  });

  test('Keluar -> login ulang tanpa restart: pemicu aktif, status reset, tarik semua data',
      () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final settings = SettingsRepository(db);
    await settings.setOwnerUid('u1');
    await settings.setSyncCursor('c9');
    await settings.setSyncLastSuccessAt('2026-12-18T08:00:00.000Z');
    await settings.setSyncError(code: 'network', message: 'Gagal');
    await settings.setSyncBlockedRows(
      encodeBlockedRows([
        const SyncBlockedEntry(
          entity: 'debts',
          id: 'local-1',
          updatedAt: '2026-12-19T00:00:00.000Z',
          reason: 'not_allowed',
        ),
      ]),
    );
    await db.into(db.debts).insert(
          DebtRow(
            id: 'local-1',
            arah: 'piutang',
            nama: 'Lokal',
            nomorWa: null,
            nominalTotal: 100000,
            tanggalPinjam: '2026-12-01',
            jatuhTempo: '2026-12-20',
            catatan: null,
            pengingatH3: true,
            pengingatH1: true,
            pengingatH0: true,
            createdAt: '2026-12-01T00:00:00.000Z',
            updatedAt: '2026-12-19T00:00:00.000Z',
            deletedAt: null,
            isDirty: true,
          ).toCompanion(true),
        );

    final store = DriftSyncStore(db, settings);
    final api = FakeSyncApi(
      onPull: (call) async => PullResponse(
        debts: [debtJson(id: 'server-1', nama: 'DariServer')],
        payments: const [],
        nextCursor: 'c10',
        hasMore: false,
      ),
    );
    var ownerAllowed = true;
    final c = SyncController(
      engine: engineFor(store, api),
      store: store,
      settings: settings,
      isOwnerAllowed: () => ownerAllowed,
      debounceDuration: const Duration(milliseconds: 20),
    );

    // Sinkron terakhir Keluar -> hapus data & state akun/sinkron -> signOut.
    await c.prepareForLogout();
    final finalRun = await c.runFinalSync();
    expect(finalRun.ok, isTrue);
    await store.wipeLocalData();
    ownerAllowed = false;
    c.resetAfterSignOut();

    expect(c.isPaused, isFalse);
    expect(c.state.lastSyncAt, isNull);
    expect(c.state.errorCode, isNull);
    expect(c.state.errorMessage, isNull);
    expect(c.state.pendingCount, 0);
    expect(c.state.blockedCount, 0);
    expect((await settings.get()).syncCursor, isNull);
    expect(await db.select(db.debts).get(), isEmpty);

    // Login ulang tanpa restart: gate kembali mengizinkan -> sinkron jalan.
    ownerAllowed = true;
    final afterLogin = await c.triggerNow();
    expect(afterLogin.ok, isTrue);
    expect(afterLogin.pulledDebts, 1);
    expect(api.pullCalls.length, 2);
    expect(api.pullCalls.first.cursor, 'c9');
    expect(api.pullCalls.last.cursor, isNull);
    final rows = await db.select(db.debts).get();
    expect(rows.single.id, 'server-1');
    expect(rows.single.nama, 'DariServer');
    expect(rows.single.isDirty, isFalse);
    expect((await settings.get()).syncCursor, 'c10');
    expect(c.state.lastSyncAt, isNotNull);
  });

  test('syncBlockedMessage tetap menjelaskan baris terblokir tanpa error baru', () {
    expect(
      syncBlockedMessage(const SyncUiState(pendingCount: 3, blockedCount: 2)),
      contains('2 ditolak server'),
    );
    expect(
      syncBlockedMessage(const SyncUiState(pendingCount: 1, blockedCount: 1)),
      isNotNull,
    );
    expect(syncBlockedMessage(const SyncUiState()), isNull);
  });

  test('statusLabel mengikuti urutan: Menyinkronkan, Gagal, Menunggu, Tersinkron', () {
    expect(const SyncUiState().statusLabel, 'Menunggu (0)');
    expect(
      const SyncUiState(isSyncing: true).statusLabel,
      'Menyinkronkan...',
    );
    expect(
      const SyncUiState(pendingCount: 3).statusLabel,
      'Menunggu (3)',
    );
    expect(
      const SyncUiState(errorCode: 'timestamp_in_future', pendingCount: 3)
          .statusLabel,
      'Gagal',
    );
    final local = DateTime.parse('2026-12-19T10:05:00.000Z').toLocal();
    final hh = local.hour.toString().padLeft(2, '0');
    final mm = local.minute.toString().padLeft(2, '0');
    expect(
      SyncUiState(lastSyncAt: '2026-12-19T10:05:00.000Z').statusLabel,
      'Tersinkron $hh:$mm',
    );
  });

  group('isSyncing selalu kembali false setelah run', () {
    test('sukses: isSyncing false, label Tersinkron', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final settings = SettingsRepository(db);
      final store = DriftSyncStore(db, settings);
      final c = controller(
        engine: engineFor(store, FakeSyncApi()),
        store: store,
        settings: settings,
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));

      final outcome = await c.triggerNow();

      expect(outcome.ok, isTrue);
      expect(c.state.isSyncing, isFalse);
      expect(c.state.errorCode, isNull);
      expect(c.state.statusLabel, startsWith('Tersinkron '));
    });

    test('gagal (network): isSyncing false, label Gagal', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final settings = SettingsRepository(db);
      await db.into(db.debts).insert(_dirtyDebtRow('d1'));
      final store = DriftSyncStore(db, settings);
      final api = FakeSyncApi(
        onPush: (_) async =>
            throw const SyncTransportException('Tidak bisa terhubung ke server.'),
      );
      final c = controller(
        engine: engineFor(store, api),
        store: store,
        settings: settings,
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));

      final outcome = await c.triggerNow();

      expect(outcome.ok, isFalse);
      expect(c.state.isSyncing, isFalse);
      expect(c.state.errorCode, 'network');
      expect(c.state.statusLabel, 'Gagal');
    });

    test('exception saat engine & refresh status melempar: isSyncing false', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final settings = SettingsRepository(db);
      await db.into(db.debts).insert(_dirtyDebtRow('d1'));
      final store = _ThrowingCountStore(db, settings);
      final api = FakeSyncApi(
        onPush: (_) async =>
            throw const SyncTransportException('Tidak bisa terhubung ke server.'),
      );
      final c = controller(
        engine: engineFor(store, api),
        store: store,
        settings: settings,
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));

      await expectLater(c.triggerNow(), throwsStateError);

      expect(c.state.isSyncing, isFalse);
      expect(c.state.statusLabel, isNot('Menyinkronkan...'));

      // Pemicu tidak terkunci oleh run yang melempar.
      store.fail = false;
      final next = await c.triggerNow();
      expect(next.ok, isFalse);
      expect(next.errorCode, 'network');
      expect(c.state.isSyncing, isFalse);
      expect(c.state.statusLabel, 'Gagal');
    });
  });

  group('status saat pengiriman profil', () {
    test('Menyinkronkan... selama profil dikirim, lalu status benar setelah profil sukses',
        () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final settings = SettingsRepository(db);
      await settings.setSyncError(
        code: 'BELUM_ADA_PROFIL',
        message: 'Profil belum ada di server.',
      );
      final store = DriftSyncStore(db, settings);
      final api = FakeSyncApi();
      final c = controller(
        engine: engineFor(store, api),
        store: store,
        settings: settings,
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(c.state.statusLabel, 'Gagal');

      c.setProfileSyncing(true);
      expect(c.state.statusLabel, 'Menyinkronkan...');

      // Profil sukses di server: error lama dibersihkan ProfileSyncService.
      await settings.setSyncError();
      c.setProfileSyncing(false);
      await c.onProfileSyncFinished();

      final current = await settings.get();
      expect(current.syncLastErrorCode, isNull);
      expect(current.syncLastSuccessAt, isNotNull);
      expect(c.state.isSyncing, isFalse);
      expect(c.state.statusLabel, startsWith('Tersinkron'));
    });

    test('setProfileSyncing(false) saat engine masih berjalan tidak mematikan Menyinkronkan...',
        () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final settings = SettingsRepository(db);
      final gate = Completer<PullResponse>();
      final api = FakeSyncApi(onPull: (call) => gate.future);
      final store = DriftSyncStore(db, settings);
      final c = controller(
        engine: engineFor(store, api),
        store: store,
        settings: settings,
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));

      final run = c.triggerNow();
      expect(c.state.statusLabel, 'Menyinkronkan...');
      c.setProfileSyncing(false);
      expect(c.state.statusLabel, 'Menyinkronkan...');

      gate.complete(
        const PullResponse(
          debts: [],
          payments: [],
          nextCursor: null,
          hasMore: false,
        ),
      );
      await run;

      expect(c.state.isSyncing, isFalse);
      expect(c.state.statusLabel, startsWith('Tersinkron'));
    });
  });

  group('ensureCurrentUserProfile', () {
    late AppDatabase db;
    late SettingsRepository settings;

    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
      settings = SettingsRepository(db);
    });

    tearDown(() async => db.close());

    ProfileSyncService serviceFor(AuthApi auth, ProfileSyncApi api) =>
        ProfileSyncService(auth: auth, settings: settings, api: api);

    test('menunggu register selesai lalu mengirim nama dari form; sukses bila uid cocok',
        () async {
      final auth = _EnsureAuthApi('uid-new');
      final register = Completer<bool>();
      await settings.setPendingProfile(nama: 'Nama Dari Form');
      Map<String, dynamic>? captured;
      var postCount = 0;
      final api = ProfileSyncApi(
        client: MockClient((req) async {
          postCount++;
          captured = jsonDecode(req.body) as Map<String, dynamic>;
          return http.Response('{}', 200);
        }),
        baseUrl: 'https://example.test',
      );

      final future = ensureCurrentUserProfile(
        auth: auth,
        profileSync: serviceFor(auth, api),
        settings: settings,
        registrationInFlight: register.future,
      );
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(postCount, 0);

      auth.displayName = 'Nama Dari Form';
      register.complete(true);

      expect(await future, isTrue);
      expect(postCount, 1);
      expect(captured!['nama'], 'Nama Dari Form');
      final s = await settings.get();
      expect(s.profileSyncUid, 'uid-new');
    });

    test('register gagal: tidak mengirim profil sebelum nama tersimpan', () async {
      final auth = _EnsureAuthApi('uid-new');
      await settings.setPendingProfile(nama: 'Nama Dari Form');
      var postCount = 0;
      final api = ProfileSyncApi(
        client: MockClient((req) async {
          postCount++;
          return http.Response('{}', 200);
        }),
        baseUrl: 'https://example.test',
      );

      final ok = await ensureCurrentUserProfile(
        auth: auth,
        profileSync: serviceFor(auth, api),
        settings: settings,
        registrationInFlight: Future.value(false),
      );

      expect(ok, isFalse);
      expect(postCount, 0);
    });

    test('sukses hanya bila profileSyncUid sama dengan uid yang sedang login',
        () async {
      final auth = _EnsureAuthApi('uid-baru');
      await settings.setProfileSyncUid('uid-lama');
      await settings.setPendingProfile(nama: 'Budi');
      final api = ProfileSyncApi(
        client: MockClient((req) async => http.Response('{"code":"ERR"}', 500)),
        baseUrl: 'https://example.test',
      );

      final ok = await ensureCurrentUserProfile(
        auth: auth,
        profileSync: serviceFor(auth, api),
        settings: settings,
      );

      expect(ok, isFalse);
      final s = await settings.get();
      expect(s.profileSyncUid, 'uid-lama');
    });
  });
}

class _EnsureUser implements User {
  _EnsureUser(this.uid, this.displayName);
  @override
  final String uid;
  @override
  final String? displayName;
  @override
  String? get email => 'baru@x.com';
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _EnsureAuthApi implements AuthApi {
  _EnsureAuthApi(this._uid);
  final String? _uid;
  String? displayName;

  @override
  User? get currentUser =>
      _uid == null ? null : _EnsureUser(_uid, displayName);

  @override
  Future<String?> getIdToken({bool forceRefresh = false}) async => 'token';

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

DebtRow _dirtyDebtRow(String id) => DebtRow(
      id: id,
      arah: 'piutang',
      nama: 'Budi',
      nomorWa: null,
      nominalTotal: 100000,
      tanggalPinjam: '2026-12-01',
      jatuhTempo: '2026-12-20',
      catatan: null,
      pengingatH3: true,
      pengingatH1: true,
      pengingatH0: true,
      createdAt: '2026-12-01T00:00:00.000Z',
      updatedAt: '2026-12-19T00:00:00.000Z',
      deletedAt: null,
      isDirty: true,
    );

class _ThrowingCountStore extends DriftSyncStore {
  _ThrowingCountStore(super.db, super.settings);

  bool fail = true;

  @override
  Future<int> countUnsent() async {
    if (fail) throw StateError('Store gagal');
    return super.countUnsent();
  }
}
