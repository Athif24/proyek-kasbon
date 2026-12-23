import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'package:kasbon_mobile/core/database/app_database.dart';
import 'package:kasbon_mobile/core/database/database_provider.dart';
import 'package:kasbon_mobile/core/services/notification_api.dart';
import 'package:kasbon_mobile/core/services/reminder_scheduler.dart';
import 'package:kasbon_mobile/core/services/service_providers.dart';
import 'package:kasbon_mobile/features/auth/providers/auth_provider.dart';
import 'package:kasbon_mobile/features/profile/screens/profile_screen.dart';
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

class _FakeUser implements User {
  _FakeUser({required this.uid, this.email, this.displayName});
  @override
  final String uid;
  @override
  final String? email;
  @override
  final String? displayName;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('Profil menampilkan akun, grup AKUN, dan data', (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          notificationServiceProvider.overrideWithValue(_FakeNotificationApi()),
          reminderSchedulerProvider.overrideWithValue(_FakeScheduler()),
          authStateProvider.overrideWith((ref) => Stream.value(_FakeUser(uid: 'u1', email: 'budi@example.com', displayName: 'Budi'))),
        ],
        child: const MaterialApp(home: ProfileScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Profil'), findsOneWidget);
    expect(find.text('Budi'), findsWidgets);
    expect(find.text('budi@example.com'), findsOneWidget);
    expect(find.text('AKUN'), findsOneWidget);
    expect(find.byKey(const Key('profile-change-password')), findsOneWidget);
    expect(find.byKey(const Key('profile-logout')), findsOneWidget);
    expect(find.byKey(const Key('profile-reminder-switch')), findsOneWidget);
    expect(find.byKey(const Key('profile-wa-template')), findsOneWidget);
    expect(find.byKey(const Key('profile-backup-export')), findsOneWidget);
  });
}
