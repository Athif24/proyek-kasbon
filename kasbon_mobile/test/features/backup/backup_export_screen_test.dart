import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/timezone.dart' as tz;

import 'package:kasbon_mobile/core/database/app_database.dart';
import 'package:kasbon_mobile/core/database/database_provider.dart';
import 'package:kasbon_mobile/core/services/notification_api.dart';
import 'package:kasbon_mobile/core/services/reminder_scheduler.dart';
import 'package:kasbon_mobile/core/services/service_providers.dart';
import 'package:kasbon_mobile/core/services/share_api.dart';
import 'package:kasbon_mobile/features/backup/screens/backup_export_screen.dart';
import 'package:kasbon_mobile/models/reminder_jadwal.dart';

class _FakeShare implements ShareApi {
  final List<String> files = [];

  @override
  Future<void> shareFile(File file, {String? subject}) async {
    files.add(file.path);
  }
}

class _FakeNotification implements NotificationApi {
  @override
  final ValueNotifier<String?> tapPayload = ValueNotifier<String?>(null);
  @override
  Future<void> initialize() async {}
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
    expect(find.text('Cadangkan'), findsWidgets);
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

    await tester.tap(find.byKey(const Key('export-filter-bulanIni')));
    await tester.pumpAndSettle();

    expect(find.text('0 catatan akan diekspor.'), findsOneWidget);
    expect(
      find.byKey(const Key('export-filter-bulanIni')),
      findsOneWidget,
    );
  });
}
