import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:kasbon_mobile/core/database/app_database.dart';
import 'package:kasbon_mobile/core/database/database_provider.dart';
import 'package:kasbon_mobile/core/services/notification_api.dart';
import 'package:kasbon_mobile/core/services/reminder_scheduler.dart';
import 'package:kasbon_mobile/core/services/service_providers.dart';
import 'package:kasbon_mobile/features/profile/screens/wa_template_editor_screen.dart';
import 'package:kasbon_mobile/models/reminder_jadwal.dart';
import 'package:timezone/timezone.dart' as tz;

class _FakeNotificationApi implements NotificationApi {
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
  testWidgets('Editor template menampilkan tab, chip, pratinjau, dan simpan',
      (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          notificationServiceProvider.overrideWithValue(_FakeNotificationApi()),
          reminderSchedulerProvider.overrideWithValue(_FakeScheduler()),
        ],
        child: const MaterialApp(home: WaTemplateEditorScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Template pesan'), findsOneWidget);
    expect(find.text('Piutang'), findsWidgets);
    expect(find.text('Hutang saya'), findsWidgets);
    expect(find.byKey(const Key('wa-template-field')), findsOneWidget);
    expect(find.byKey(const Key('chip-{nama}')), findsOneWidget);
    expect(find.byKey(const Key('chip-{nominal}')), findsOneWidget);
    expect(find.byKey(const Key('chip-{tanggal}')), findsOneWidget);
    expect(find.byKey(const Key('wa-template-preview')), findsOneWidget);
    expect(find.textContaining('Budi'), findsWidgets);
    expect(find.textContaining('Rp 900.000'), findsWidgets);
    expect(find.byKey(const Key('wa-template-save')), findsOneWidget);
    expect(find.byKey(const Key('wa-template-reset')), findsOneWidget);
  });
}
