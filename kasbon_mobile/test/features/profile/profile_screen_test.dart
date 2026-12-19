import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:kasbon_mobile/core/database/app_database.dart';
import 'package:kasbon_mobile/core/database/database_provider.dart';
import 'package:kasbon_mobile/core/services/notification_api.dart';
import 'package:kasbon_mobile/core/services/reminder_scheduler.dart';
import 'package:kasbon_mobile/core/services/service_providers.dart';
import 'package:kasbon_mobile/features/profile/screens/profile_screen.dart';
import 'package:kasbon_mobile/models/reminder_jadwal.dart';
import 'package:timezone/timezone.dart' as tz;

class _FakeNotificationApi implements NotificationApi {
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
  int count = 0;
  @override
  Future<void> rescheduleDebt(String debtId, {tz.TZDateTime? now}) async {}
  @override
  Future<void> rescheduleAll({tz.TZDateTime? now}) async {
    count++;
  }
}

void main() {
  testWidgets('Profil menampilkan bagian utama pengaturan', (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          notificationServiceProvider.overrideWithValue(_FakeNotificationApi()),
          reminderSchedulerProvider.overrideWithValue(_FakeScheduler()),
        ],
        child: const MaterialApp(home: ProfileScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Profil'), findsOneWidget);
    expect(find.text('Akun lokal'), findsOneWidget);
    expect(find.text('Data tersimpan di HP ini'), findsOneWidget);
    expect(find.byKey(const Key('profile-active-count')), findsOneWidget);
    expect(find.byKey(const Key('profile-reminder-switch')), findsOneWidget);
    expect(find.byKey(const Key('profile-reminder-time')), findsOneWidget);
    expect(find.byKey(const Key('profile-wa-template')), findsOneWidget);
    expect(find.byKey(const Key('profile-export')), findsOneWidget);
    expect(find.text('Cadangkan & Ekspor'), findsOneWidget);
    expect(find.text('Cadangkan dan ekspor data'), findsOneWidget);
    expect(find.text('Segera'), findsNothing);

    await tester.scrollUntilVisible(
      find.text('Agar pengingat andal'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    expect(find.text('Agar pengingat andal'), findsOneWidget);
    expect(find.textContaining('Izin notifikasi'), findsWidgets);
    expect(find.byKey(const Key('profile-uji-notifikasi')), findsOneWidget);
  });
}
