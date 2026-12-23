import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:kasbon_mobile/features/sync/data/sync_api.dart';
import 'package:kasbon_mobile/features/sync/data/sync_models.dart';
import 'package:kasbon_mobile/features/sync/data/sync_service.dart';
import 'package:kasbon_mobile/features/sync/providers/sync_provider.dart';

import 'test_fakes.dart';

void main() {
  SyncEngine engine({
    required FakeSyncStore store,
    required FakeSyncApi api,
    int pushBatchLimit = syncPushBatchLimit,
    Future<void> Function()? onPullApplied,
  }) =>
      SyncEngine(
        store: store,
        api: api,
        getIdToken: () async => 'token',
        ensureProfile: () async => true,
        pushBatchLimit: pushBatchLimit,
        nowUtc: () => '2026-12-19T10:00:00.000Z',
        onPullApplied: onPullApplied,
      );

  test('push debts dulu lalu payments, batch <= 200, pull semua halaman lalu apply & kursor',
      () async {
    final debts = [
      for (var i = 0; i < 201; i++)
        fakeDebt(id: 'd${i.toString().padLeft(3, '0')}'),
    ];
    final payments = [
      fakePayment(id: 'p1', debtId: 'd000'),
      fakePayment(id: 'p2', debtId: 'd200'),
    ];
    final store = FakeSyncStore(debts: debts, payments: payments);
    final api = FakeSyncApi(
      onPull: (call) async => PullResponse(
        debts: call.cursor == null ? const [] : [debtJson(id: 'server-1')],
        payments: const [],
        nextCursor: call.cursor == null ? 'c1' : 'c2',
        hasMore: call.cursor == null,
      ),
    );
    final events = <String>[];
    final result = await engine(
      store: store,
      api: api,
      onPullApplied: () async {
        events.add('onPullApplied');
      },
    ).run();

    expect(result.ok, isTrue);
    expect(api.pushCalls.length, 2);
    // Urutan: semua debts dulu, payments menyusul setelah debts habis.
    expect(api.pushCalls[0].debts.length, 200);
    expect(api.pushCalls[0].payments, isEmpty);
    expect(api.pushCalls[1].debts.length, 1);
    expect(api.pushCalls[1].payments.length, 2);
    expect(api.pullCalls.map((c) => c.cursor).toList(), [null, 'c1']);
    expect(store.applyCount, 1);
    expect(store.cursor, 'c2');
    // onPullApplied dipanggil setelah apply & simpan kursor.
    expect(store.eventLog.sublist(store.eventLog.length - 2), [
      'apply',
      'cursor:c2',
    ]);
    expect(events, ['onPullApplied']);
    expect(store.lastSuccessAt, '2026-12-19T10:00:00.000Z');
    expect(store.eventLog.where((e) => e.startsWith('clear:')).length, 203);
    expect(result.pushedDebts, 201);
    expect(result.pushedPayments, 2);
  });

  test('dirty berubah saat dikirim: isDirty tidak dibersihkan bila updated_at berubah',
      () async {
    final snapshotDebt = fakeDebt(updatedAt: '2026-12-19T00:00:00.000Z');
    final store = FakeSyncStore(
      debts: [snapshotDebt],
      onClearDirty: (entity, id, sentUpdatedAt) async {
        // Saat pengiriman selesai, baris lokal sudah diubah pengguna.
        expect(sentUpdatedAt, '2026-12-19T00:00:00.000Z');
      },
    );
    final api = FakeSyncApi();
    final result = await engine(store: store, api: api).run();

    expect(result.ok, isTrue);
    expect(store.debts.single.updatedAt, '2026-12-19T00:00:00.000Z');
    // Engine memanggil clearDirtyIfUnchanged dengan updated_at snapshot;
    // keputusan final ada di WHERE updated_at = ? pada DAO (diuji di store test).
    expect(store.eventLog, contains('clear:debts:d1'));
  });

  test('kursor lanjut setelah gagal: pull page 2 gagal, apply & kursor tidak berubah',
      () async {
    final store = FakeSyncStore(cursor: 'old');
    final api = FakeSyncApi(
      onPull: (call) async {
        if (call.cursor == 'old') {
          return PullResponse(
            debts: [debtJson(id: 'd1')],
            payments: const [],
            nextCursor: 'page2',
            hasMore: true,
          );
        }
        throw const SyncTransportException('Tidak bisa terhubung ke server.');
      },
    );

    final result = await engine(store: store, api: api).run();

    expect(result.ok, isFalse);
    expect(result.errorMessage, 'Tidak bisa terhubung ke server.');
    expect(store.applyCount, 0);
    expect(store.saveCursorCount, 0);
    expect(store.cursor, 'old');
    expect(store.lastSuccessAt, isNull);
  });

  test('not_allowed & rejected diingat, tidak dikirim ulang, dicoba lagi saat baris berubah',
      () async {
    final store = FakeSyncStore(
      debts: [
        fakeDebt(id: 'd1', updatedAt: '2026-12-19T00:00:00.000Z'),
        fakeDebt(id: 'd2', updatedAt: '2026-12-19T00:00:00.000Z'),
      ],
    );
    final api = FakeSyncApi(
      onPush: (call) async => PushResponse(
        acceptedDebts: const [],
        acceptedPayments: const [],
        skipped: [
          PushRowResult(
            entity: 'debts',
            id: 'd1',
            reason: 'not_allowed',
          ),
        ],
        rejected: [
          PushRowResult(
            entity: 'debts',
            id: 'd2',
            reason: 'invalid_payload',
          ),
        ],
      ),
    );
    final e = engine(store: store, api: api);

    final first = await e.run();
    expect(first.ok, isTrue);
    expect(first.hasUnsent, isTrue);
    expect(first.blockedCount, 2);
    expect(store.blocked.length, 2);

    // Siklus kedua: tidak ada baris dikirim ulang.
    final second = await e.run();
    expect(api.pushCalls.length, 1);
    expect(second.hasUnsent, isTrue);
    expect(second.blockedCount, 2);
    expect(store.debts.length, 2);

    // Baris d1 berubah => catatan lama tak cocok, dikirim lagi sekali.
    store.debts[0] = fakeDebt(id: 'd1', updatedAt: '2026-12-19T00:00:01.000Z');
    await e.run();
    expect(api.pushCalls.length, 2);
    expect(api.pushCalls[1].debts.map((d) => d.id), ['d1']);
    expect(store.blocked.firstWhere((b) => b.id == 'd2').reason, 'invalid_payload');
    expect(
      store.blocked.firstWhere((b) => b.id == 'd1').updatedAt,
      '2026-12-19T00:00:01.000Z',
    );
  });

  test('rejected dengan id null tetap menandai status gagal tanpa crash', () async {
    final store = FakeSyncStore(debts: [fakeDebt()]);
    final api = FakeSyncApi(
      onPush: (call) async => PushResponse.fromJson({
        'accepted': {'debts': [], 'payments': []},
        'skipped': [],
        'rejected': [
          {'entity': 'debts', 'id': null, 'reason': 'invalid_payload'},
        ],
      }),
    );

    final result = await engine(store: store, api: api).run();

    expect(result.ok, isTrue);
    expect(result.errorCode, 'partial_rejected');
    expect(result.hasUnsent, isTrue);
    expect(store.debts, hasLength(1));
  });

  test('payment not_allowed karena induk debt belum terkirim tidak masuk blokir',
      () async {
    final store = FakeSyncStore(
      debts: [fakeDebt(id: 'd1')],
      payments: [fakePayment(id: 'p1', debtId: 'd1')],
      blocked: [
        SyncBlockedEntry(
          entity: 'debts',
          id: 'd1',
          updatedAt: '2026-12-19T00:00:00.000Z',
          reason: 'not_allowed',
        ),
      ],
    );
    var calls = 0;
    final api = FakeSyncApi(
      onPush: (call) async {
        calls++;
        if (calls == 1) {
          expect(call.debts, isEmpty);
          expect(call.payments.map((p) => p.id), ['p1']);
          return PushResponse(
            acceptedDebts: const [],
            acceptedPayments: const [],
            skipped: [
              PushRowResult(entity: 'payments', id: 'p1', reason: 'not_allowed'),
            ],
            rejected: const [],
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
    final e = engine(store: store, api: api);

    final first = await e.run();
    expect(first.ok, isTrue);
    expect(first.hasUnsent, isTrue);
    expect(store.blocked.map((b) => '${b.entity}:${b.id}'), ['debts:d1']);
    expect(store.payments, hasLength(1));

    // Setelah induk debt terkirim, payment dicoba lagi & diterima.
    store.blocked = const [];
    final retry = await e.run();
    expect(retry.ok, isTrue);
    expect(retry.hasUnsent, isFalse);
    expect(calls, 2);
    expect(store.payments, isEmpty);
  });

  test('payment not_allowed dengan induk debt dirty yang ikut ditolak tidak dibekukan',
      () async {
    final store = FakeSyncStore(
      debts: [fakeDebt(id: 'd1')],
      payments: [fakePayment(id: 'p1', debtId: 'd1')],
    );
    final api = FakeSyncApi(
      onPush: (call) async => PushResponse(
        acceptedDebts: const [],
        acceptedPayments: const [],
        skipped: [
          PushRowResult(entity: 'debts', id: 'd1', reason: 'not_allowed'),
          PushRowResult(entity: 'payments', id: 'p1', reason: 'not_allowed'),
        ],
        rejected: const [],
      ),
    );

    final result = await engine(store: store, api: api).run();

    expect(result.ok, isTrue);
    expect(store.blocked.map((b) => '${b.entity}:${b.id}'), ['debts:d1']);
    expect(store.payments, hasLength(1));
  });

  test('timestamp_in_future tidak membekukan & tidak menghentikan batch lain, retry tiap siklus',
      () async {
    final store = FakeSyncStore(
      debts: [
        fakeDebt(id: 'd1'),
        fakeDebt(id: 'd2'),
      ],
      payments: [fakePayment(id: 'p1', debtId: 'd2')],
    );
    final api = FakeSyncApi(
      onPush: (call) async {
        if (call.debts.any((d) => d.id == 'd1')) {
          return PushResponse(
            acceptedDebts: const [],
            acceptedPayments: const [],
            skipped: const [],
            rejected: [
              PushRowResult(
                entity: 'debts',
                id: 'd1',
                reason: 'timestamp_in_future',
              ),
            ],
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
    final e = engine(store: store, api: api, pushBatchLimit: 1);

    final first = await e.run();
    expect(first.ok, isTrue);
    expect(api.pushCalls.length, 3);
    expect(store.blocked, isEmpty);
    expect(first.errorCode, 'timestamp_in_future');
    expect(first.errorMessage, syncTimestampInFutureMessage);
    expect(store.errorMessage, syncTimestampInFutureMessage);
    expect(first.hasUnsent, isTrue);
    expect(store.debts.map((d) => d.id), ['d1']);

    await e.run();
    expect(api.pushCalls.length, 4);
    expect(api.pushCalls.last.debts.map((d) => d.id), ['d1']);
    expect(store.blocked, isEmpty);
    expect(store.errorMessage, syncTimestampInFutureMessage);
  });

  test('timestamp_in_future menampilkan pesan wajib dan data tetap tersimpan',
      () async {
    final store = FakeSyncStore(debts: [fakeDebt()]);
    final api = FakeSyncApi(
      onPush: (call) async => PushResponse(
        acceptedDebts: const [],
        acceptedPayments: const [],
        skipped: const [],
        rejected: [
          PushRowResult(
            entity: 'debts',
            id: 'd1',
            reason: 'timestamp_in_future',
          ),
        ],
      ),
    );

    final result = await engine(store: store, api: api).run();

    expect(result.errorCode, 'timestamp_in_future');
    expect(
      result.errorMessage,
      'Jam HP tidak sesuai, aktifkan waktu otomatis',
    );
    expect(store.errorMessage, 'Jam HP tidak sesuai, aktifkan waktu otomatis');
    expect(store.debts, hasLength(1));
    expect(result.hasUnsent, isTrue);
    expect(
      logoutNeedsWarning(result),
      isTrue,
      reason: 'errorCode != null => Keluar tetap perlu peringatan',
    );
  });

  test('403 BELUM_ADA_PROFIL: buat profil lalu ulangi push sekali', () async {
    final store = FakeSyncStore(debts: [fakeDebt()]);
    var ensureCalls = 0;
    var pushCalls = 0;
    final api = FakeSyncApi(
      onPush: (call) async {
        pushCalls++;
        if (pushCalls == 1) throw SyncProfileMissingException();
        return PushResponse(
          acceptedDebts: ['d1'],
          acceptedPayments: const [],
          skipped: const [],
          rejected: const [],
        );
      },
    );
    final e = SyncEngine(
      store: store,
      api: api,
      getIdToken: () async => 'token',
      ensureProfile: () async {
        ensureCalls++;
        return true;
      },
    );

    final result = await e.run();

    expect(ensureCalls, 1);
    expect(pushCalls, 2);
    expect(result.ok, isTrue);
    expect(result.hasUnsent, isFalse);
    expect(store.debts, isEmpty);
  });

  test('403 BELUM_ADA_PROFIL saat pull (akun baru tanpa baris kotor): buat profil lalu ulangi pull sekali',
      () async {
    final store = FakeSyncStore();
    var ensureCalls = 0;
    var pullCalls = 0;
    final api = FakeSyncApi(
      onPull: (call) async {
        pullCalls++;
        if (pullCalls == 1) throw SyncProfileMissingException();
        return PullResponse(
          debts: [debtJson(id: 'server-1')],
          payments: const [],
          nextCursor: 'c1',
          hasMore: false,
        );
      },
    );
    final e = SyncEngine(
      store: store,
      api: api,
      getIdToken: () async => 'token',
      ensureProfile: () async {
        ensureCalls++;
        return true;
      },
    );

    final result = await e.run();

    expect(ensureCalls, 1);
    expect(pullCalls, 2);
    expect(api.pushCalls, isEmpty);
    expect(result.ok, isTrue);
    expect(result.errorCode, isNull);
    expect(result.pulledDebts, 1);
    expect(store.applyCount, 1);
    expect(store.cursor, 'c1');
  });

  test('profil gagal dibuat saat pull: gagal tanpa mengulang tanpa henti',
      () async {
    final api = FakeSyncApi(
      onPull: (call) async => throw SyncProfileMissingException(),
    );
    var ensureCalls = 0;
    final e = SyncEngine(
      store: FakeSyncStore(),
      api: api,
      getIdToken: () async => 'token',
      ensureProfile: () async {
        ensureCalls++;
        return false;
      },
    );
    final failed = await e.run();

    expect(failed.ok, isFalse);
    expect(failed.errorCode, 'BELUM_ADA_PROFIL');
    expect(ensureCalls, 1);
    expect(api.pullCalls, hasLength(1));

    // Retry pull sekali tetap 403: tidak diulang lagi.
    var retryEnsureCalls = 0;
    final retryApi = FakeSyncApi(
      onPull: (call) async => throw SyncProfileMissingException(),
    );
    final retry = SyncEngine(
      store: FakeSyncStore(),
      api: retryApi,
      getIdToken: () async => 'token',
      ensureProfile: () async {
        retryEnsureCalls++;
        return true;
      },
    );
    final retryResult = await retry.run();

    expect(retryResult.ok, isFalse);
    expect(retryResult.errorCode, 'BELUM_ADA_PROFIL');
    expect(retryResult.errorMessage, 'Profil belum ada di server.');
    expect(retryEnsureCalls, 1);
    expect(retryApi.pullCalls, hasLength(2));
  });

  test('HttpSyncApi.pull memetakan 403 BELUM_ADA_PROFIL ke SyncProfileMissingException',
      () async {
    String? path;
    final client = MockClient((req) async {
      path = req.url.path;
      return http.Response('{"code":"BELUM_ADA_PROFIL"}', 403);
    });
    final api = HttpSyncApi(client: client, baseUrl: 'https://example.test');

    await expectLater(
      api.pull(idToken: 'token'),
      throwsA(isA<SyncProfileMissingException>()),
    );
    expect(path, '/sync/pull');
  });

  test('tombstone soft delete ikut diunggah', () async {
    final deletedAt = '2026-12-19T00:00:00.000Z';
    final store = FakeSyncStore(
      debts: [fakeDebt(deletedAt: deletedAt)],
      payments: [fakePayment(deletedAt: deletedAt)],
    );
    final api = FakeSyncApi();

    final result = await engine(store: store, api: api).run();

    expect(result.ok, isTrue);
    expect(api.pushCalls.single.debts.single.deletedAt, deletedAt);
    expect(api.pushCalls.single.payments.single.deletedAt, deletedAt);
    expect(store.debts, isEmpty);
    expect(store.payments, isEmpty);
  });
}
