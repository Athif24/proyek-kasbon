import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/timezone.dart' as tz;

import 'package:kasbon_mobile/core/backup/backup_models.dart';
import 'package:kasbon_mobile/core/backup/backup_repository.dart';
import 'package:kasbon_mobile/core/database/app_database.dart';
import 'package:kasbon_mobile/core/database/database_provider.dart';
import 'package:kasbon_mobile/core/services/notification_api.dart';
import 'package:kasbon_mobile/core/services/reminder_scheduler.dart';
import 'package:kasbon_mobile/core/services/service_providers.dart';
import 'package:kasbon_mobile/core/services/share_api.dart';
import 'package:kasbon_mobile/core/settings/data/settings_repository.dart';
import 'package:kasbon_mobile/features/backup/providers/backup_provider.dart';
import 'package:kasbon_mobile/features/backup/screens/backup_export_screen.dart';
import 'package:kasbon_mobile/models/reminder_jadwal.dart';
import 'package:share_plus/share_plus.dart';

class _FakeShare implements ShareApi {
  final List<String> files = [];
  ShareResultStatus status = ShareResultStatus.success;

  @override
  Future<ShareResult> shareFile(File file, {String? subject}) async {
    files.add(file.path);
    return ShareResult('ok', status);
  }
}

class _FakeBackupRepository extends BackupRepository {
  _FakeBackupRepository(AppDatabase db, SettingsRepository settings)
      : super(db, settings, _NoopScheduler());

  static final _data = BackupData(
    backupFormatVersion: BackupFormat.current,
    schemaVersion: 2,
    exportedAt: '2026-12-19T07:05:00.000Z',
    debts: const [],
    payments: const [],
    settings: const BackupSettings(
      notificationsEnabled: true,
      reminderHour: 8,
      reminderMinute: 30,
      waTemplatePiutang: 'P',
      waTemplateHutang: 'H',
    ),
  );

  @override
  Future<BackupData> kumpulkanData() async {
    return _data;
  }

  @override
  Future<File> tulis(BackupData data) async {
    return File('${Directory.systemTemp.path}/kasbon-test-backup.json');
  }
}

class _NoopScheduler implements ReminderSchedulerApi {
  @override
  Future<void> rescheduleDebt(String debtId, {tz.TZDateTime? now}) async {}

  @override
  Future<void> rescheduleAll({tz.TZDateTime? now}) async {}
}

class _FakeNotification implements NotificationApi {
  @override
  final ValueNotifier<String?> tapPayload = ValueNotifier<String?>(null);
  @override
  Future<void> initialize() async {}

  @override
  Future<bool?> requestPermission() => requestNotificationsPermissionOnce();

  @override
  Future<void> openNotificationSettings() async {}

  @override
  Future<void> openExactAlarmSettings() async {}
  @override
  Future<bool?> requestNotificationsPermissionOnce() async => true;
  @override
  Future<bool?> areNotificationsEnabled() async => true;
  @override
  Future<void> schedule(ReminderJadwal jadwal) async {}
  @override
  Future<void> cancelDebt(String debtId) async {}
  @override
  Future<void> cancel(int notificationId) async {}
  @override
  Future<void> cancelAll() async {}
  @override
  Future<void> ujiNotifikasi() async {}
}

class _FakeScheduler implements ReminderSchedulerApi {
  @override
  Future<void> rescheduleDebt(String debtId, {tz.TZDateTime? now}) async {}

  @override
  Future<void> rescheduleAll({tz.TZDateTime? now}) async {}
}

void main() {
  testWidgets('Layar Cadangkan & Ekspor menampilkan tiga bagian utama',
      (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          notificationServiceProvider.overrideWithValue(_FakeNotification()),
          reminderSchedulerProvider.overrideWithValue(_FakeScheduler()),
          shareServiceProvider.overrideWithValue(_FakeShare()),
        ],
        child: const MaterialApp(home: BackupExportScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Cadangkan & Ekspor'), findsOneWidget);
    expect(find.text('Cadangkan data'), findsOneWidget);
    expect(
      find.textContaining('berisi nama dan nomor WhatsApp'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('backup-last-never')), findsOneWidget);
    expect(find.byKey(const Key('backup-now')), findsOneWidget);
    expect(find.byKey(const Key('restore-pick')), findsOneWidget);
    expect(find.byKey(const Key('export-filter-semua')), findsOneWidget);
    expect(find.byKey(const Key('export-filter-belumLunas')), findsOneWidget);
    expect(find.byKey(const Key('export-filter-bulanIni')), findsOneWidget);
    expect(find.byKey(const Key('export-count')), findsOneWidget);
    expect(find.text('0 catatan akan diekspor.'), findsOneWidget);
    expect(find.byKey(const Key('export-pdf')), findsOneWidget);
    expect(find.byKey(const Key('export-xlsx')), findsOneWidget);
  });


  testWidgets('Share success mencatat waktu dan menampilkan pesan sukses',
      (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final share = _FakeShare();
    final container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        notificationServiceProvider.overrideWithValue(_FakeNotification()),
        reminderSchedulerProvider.overrideWithValue(_FakeScheduler()),
        backupRepositoryProvider.overrideWithValue(
          _FakeBackupRepository(db, SettingsRepository(db)),
        ),
        shareServiceProvider.overrideWithValue(share),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: BackupExportScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Cadangkan sekarang'));
    await tester.pumpAndSettle();

    expect(share.files, hasLength(1));
    expect(find.text('Cadangan dibagikan.'), findsOneWidget);
    final settings = await container.read(settingsRepositoryProvider).get();
    expect(settings.lastBackupAt, isNotNull);
  });

  testWidgets('Share dismissed tidak mencatat waktu dan tanpa pesan sukses',
      (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final share = _FakeShare()..status = ShareResultStatus.dismissed;
    final container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        notificationServiceProvider.overrideWithValue(_FakeNotification()),
        reminderSchedulerProvider.overrideWithValue(_FakeScheduler()),
        backupRepositoryProvider.overrideWithValue(
          _FakeBackupRepository(db, SettingsRepository(db)),
        ),
        shareServiceProvider.overrideWithValue(share),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: BackupExportScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('backup-now')));
    await tester.pumpAndSettle();

    expect(share.files, hasLength(1));
    expect(find.text('Cadangan dibagikan.'), findsNothing);
    final settings = await container.read(settingsRepositoryProvider).get();
    expect(settings.lastBackupAt, isNull);
  });

  testWidgets('Share unavailable mencatat waktu dengan pesan netral',
      (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final share = _FakeShare()..status = ShareResultStatus.unavailable;
    final container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        notificationServiceProvider.overrideWithValue(_FakeNotification()),
        reminderSchedulerProvider.overrideWithValue(_FakeScheduler()),
        backupRepositoryProvider.overrideWithValue(
          _FakeBackupRepository(db, SettingsRepository(db)),
        ),
        shareServiceProvider.overrideWithValue(share),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: BackupExportScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('backup-now')));
    await tester.pumpAndSettle();

    expect(share.files, hasLength(1));
    expect(
      find.text('Berkas cadangan dikirim ke menu berbagi.'),
      findsOneWidget,
    );
    final settings = await container.read(settingsRepositoryProvider).get();
    expect(settings.lastBackupAt, isNotNull);
  });

  testWidgets('Ganti filter ekspor mengubah jumlah catatan', (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          notificationServiceProvider.overrideWithValue(_FakeNotification()),
          reminderSchedulerProvider.overrideWithValue(_FakeScheduler()),
          shareServiceProvider.overrideWithValue(_FakeShare()),
        ],
        child: const MaterialApp(home: BackupExportScreen()),
      ),
    );
    await tester.pumpAndSettle();

    // Chip "Isi" kini berada lebih rendah setelah kartu Cadangkan diperbesar.
    await tester.ensureVisible(find.byKey(const Key('export-filter-bulanIni')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('export-filter-bulanIni')));
    await tester.pumpAndSettle();

    expect(find.text('0 catatan akan diekspor.'), findsOneWidget);
    expect(
      find.byKey(const Key('export-filter-bulanIni')),
      findsOneWidget,
    );
  });
}
