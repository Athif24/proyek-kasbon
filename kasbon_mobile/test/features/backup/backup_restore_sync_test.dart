import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:kasbon_mobile/core/backup/backup_models.dart';
import 'package:kasbon_mobile/core/backup/backup_repository.dart';
import 'package:kasbon_mobile/core/database/app_database.dart';
import 'package:kasbon_mobile/core/database/database_provider.dart';
import 'package:kasbon_mobile/core/services/service_providers.dart';
import 'package:kasbon_mobile/core/settings/data/settings_repository.dart';
import 'package:kasbon_mobile/features/backup/providers/backup_provider.dart';
import 'package:kasbon_mobile/features/sync/data/sync_models.dart';
import 'package:kasbon_mobile/features/sync/data/sync_service.dart';
import 'package:kasbon_mobile/features/sync/providers/sync_provider.dart';
import '../sync/test_fakes.dart';

class _RecordingBackupRepository extends BackupRepository {
  _RecordingBackupRepository(super.db, super.settings, super.scheduler, this.events, {this.fail = false});

  final List<String> events;
  final bool fail;

  @override
  Future<RestoreResult> pulihkan(BackupData data) async {
    events.add('restore-start');
    if (fail) throw StateError('Gagal memulihkan');
    return super.pulihkan(data);
  }
}

BackupData _backupData() => BackupData(
      backupFormatVersion: 1,
      schemaVersion: 2,
      exportedAt: '2026-12-19T00:00:00.000Z',
      debts: [
        debtJson(id: 'd-restore', nama: 'DariCadangan'),
      ],
      payments: const [],
      settings: const BackupSettings(
        notificationsEnabled: true,
        reminderHour: 8,
        reminderMinute: 30,
        waTemplatePiutang: 'P',
        waTemplateHutang: 'H',
      ),
    );

final _syncControllerOverride = syncControllerProvider.overrideWith(
  (ref) => SyncController(
    engine: ref.watch(syncEngineProvider),
    store: ref.watch(syncStoreProvider),
    settings: ref.watch(settingsRepositoryProvider),
    isOwnerAllowed: () => true,
    debounceDuration: const Duration(milliseconds: 20),
  ),
);

void main() {
  test('pemulihan menunggu sinkron aktif selesai lalu mengaktifkan pemicu lagi',
      () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final settings = SettingsRepository(db);
    final store = FakeSyncStore(debts: [fakeDebt()]);
    final events = <String>[];
    final gate = Completer<PushResponse>();
    final api = FakeSyncApi(
      onPush: (call) async {
        events.add('push-start');
        final response = await gate.future;
        events.add('push-end');
        return response;
      },
    );
    final backupRepo = _RecordingBackupRepository(
      db,
      settings,
      FakeReminderScheduler(),
      events,
    );
    final container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        syncStoreProvider.overrideWithValue(store),
        syncEngineProvider.overrideWithValue(
          SyncEngine(
            store: store,
            api: api,
            getIdToken: () async => 'token',
            ensureProfile: () async => true,
          ),
        ),
        _syncControllerOverride,
        reminderSchedulerProvider.overrideWithValue(FakeReminderScheduler()),
        backupRepositoryProvider.overrideWithValue(backupRepo),
      ],
    );
    addTearDown(container.dispose);

    final sync = container.read(syncControllerProvider.notifier);
    final activeRun = sync.triggerNow();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(events, ['push-start']);

    final restore =
        container.read(backupControllerProvider.notifier).pulihkan(_backupData());
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(sync.isPaused, isTrue);
    expect(events, ['push-start']);

    gate.complete(
      const PushResponse(
        acceptedDebts: ['d1'],
        acceptedPayments: [],
        skipped: [],
        rejected: [],
      ),
    );
    await Future.wait([activeRun, restore]);

    expect(events, ['push-start', 'push-end', 'restore-start']);
    expect(sync.isPaused, isFalse);
    final restored = await db.select(db.debts).get();
    expect(restored.single.id, 'd-restore');
    expect(restored.single.isDirty, isTrue);
    expect((await settings.get()).syncCursor, isNull);
  });

  test('pemulihan gagal tetap mengaktifkan pemicu lagi', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final settings = SettingsRepository(db);
    final store = FakeSyncStore();
    final api = FakeSyncApi();
    final container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        syncStoreProvider.overrideWithValue(store),
        syncEngineProvider.overrideWithValue(
          SyncEngine(
            store: store,
            api: api,
            getIdToken: () async => 'token',
            ensureProfile: () async => true,
          ),
        ),
        _syncControllerOverride,
        reminderSchedulerProvider.overrideWithValue(FakeReminderScheduler()),
        backupRepositoryProvider.overrideWithValue(
          _RecordingBackupRepository(
            db,
            settings,
            FakeReminderScheduler(),
            [],
            fail: true,
          ),
        ),
      ],
    );
    addTearDown(container.dispose);

    final sync = container.read(syncControllerProvider.notifier);
    await expectLater(
      container.read(backupControllerProvider.notifier).pulihkan(_backupData()),
      throwsStateError,
    );

    expect(sync.isPaused, isFalse);
    store.addDebt(fakeDebt());
    final outcome = await sync.triggerNow();
    expect(outcome.ok, isTrue);
    expect(api.pushCalls, hasLength(1));
  });
}
