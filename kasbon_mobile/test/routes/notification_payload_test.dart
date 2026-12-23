import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:kasbon_mobile/core/database/app_database.dart';
import 'package:kasbon_mobile/core/database/database_provider.dart';
import 'package:kasbon_mobile/core/services/notification_api.dart';
import 'package:kasbon_mobile/core/services/reminder_scheduler.dart';
import 'package:kasbon_mobile/core/services/service_providers.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:kasbon_mobile/features/debts/data/debt_repository.dart';
import 'package:kasbon_mobile/features/debts/data/payment_repository.dart';
import 'package:kasbon_mobile/features/home/screens/home_screen.dart';
import 'package:kasbon_mobile/main.dart';
import 'package:kasbon_mobile/models/debt_input.dart';
import 'package:kasbon_mobile/models/enums/debt_direction.dart';
import 'package:kasbon_mobile/models/reminder_jadwal.dart';
import 'package:kasbon_mobile/routes/app_router.dart';
import 'package:kasbon_mobile/routes/route_names.dart';

class FakeNotificationApi implements NotificationApi {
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

class FakeReminderScheduler implements ReminderSchedulerApi {
  int jumlahRescheduleAll = 0;

  @override
  Future<void> rescheduleDebt(String debtId, {tz.TZDateTime? now}) async {}

  @override
  Future<void> rescheduleAll({tz.TZDateTime? now}) async {
    jumlahRescheduleAll++;
  }
}

void main() {
  test('helper path mengganti :id dengan payload', () {
    expect(RoutePaths.debtDetailPath('abc-123'), '/debts/abc-123');
    expect(RoutePaths.debtDetailPath('a b'), '/debts/a%20b');
  });

  group('keputusan cold start notifikasi (logika murni)', () {
    test('gate belum initialized -> tunggu (jangan buka detail)', () {
      final d = decideColdStartNotification(
        requireAuthGate: true,
        gateInitialized: false,
        ownerAllowed: false,
      );
      expect(d, ColdStartNotificationDecision.waitForGate);
    });

    test('gate initialized tapi belum login/owner tidak cocok -> abaikan payload', () {
      final d = decideColdStartNotification(
        requireAuthGate: true,
        gateInitialized: true,
        ownerAllowed: false,
      );
      expect(d, ColdStartNotificationDecision.ignorePayload);
    });

    test('gate initialized dan owner cocok -> buka detail', () {
      final d = decideColdStartNotification(
        requireAuthGate: true,
        gateInitialized: true,
        ownerAllowed: true,
      );
      expect(d, ColdStartNotificationDecision.openDetail);
    });

    test('tanpa gate (mis. test/router injection) -> buka detail', () {
      final d = decideColdStartNotification(
        requireAuthGate: false,
        gateInitialized: false,
        ownerAllowed: false,
      );
      expect(d, ColdStartNotificationDecision.openDetail);
    });
  });

  testWidgets('payload notifikasi saat app tertutup membuka Detail', (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    final repository = DebtRepository(db, PaymentRepository(db));
    final id = await repository.addDebt(
      DebtInput(
        arah: DebtDirection.piutang,
        nama: 'Budi',
        nomorWa: '081234567890',
        nominalTotal: 100000,
        tanggalPinjam: DateTime(2026, 12, 1),
        jatuhTempo: DateTime(2026, 12, 30),
        catatan: '',
        pengingatH3: true,
        pengingatH1: true,
        pengingatH0: true,
      ),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: KasbonApp(initialNotificationPayload: id),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Page Not Found'), findsNothing);
    expect(find.text('Catat pembayaran'), findsOneWidget);

    // Detail di-push di atas Beranda, jadi Back harus kembali ke Beranda.
    await tester.tap(find.bySemanticsLabel('Kembali'));
    await tester.pumpAndSettle();
    expect(find.byType(HomeScreen), findsOneWidget);

    await db.close();
  });

  testWidgets('tap notifikasi saat app berjalan membuka Detail dan Back ke Beranda',
      (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    final repository = DebtRepository(db, PaymentRepository(db));
    final id = await repository.addDebt(
      DebtInput(
        arah: DebtDirection.piutang,
        nama: 'Budi',
        nomorWa: '081234567890',
        nominalTotal: 100000,
        tanggalPinjam: DateTime(2026, 12, 1),
        jatuhTempo: DateTime(2026, 12, 30),
        catatan: '',
        pengingatH3: true,
        pengingatH1: true,
        pengingatH0: true,
      ),
    );
    final notifikasi = FakeNotificationApi();
    final router = createAppRouter(initialLocation: RoutePaths.home);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          notificationServiceProvider.overrideWithValue(notifikasi),
        ],
        child: KasbonApp(router: router),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(HomeScreen), findsOneWidget);

    notifikasi.tapPayload.value = id;
    await tester.pumpAndSettle();
    expect(router.state.uri.path, RoutePaths.debtDetailPath(id));
    expect(find.text('Catat pembayaran'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Kembali'));
    await tester.pumpAndSettle();
    expect(find.byType(HomeScreen), findsOneWidget);

    await db.close();
  });

  testWidgets('cold start lewat notifikasi menyusun ulang jadwal', (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    final repository = DebtRepository(db, PaymentRepository(db));
    final id = await repository.addDebt(
      DebtInput(
        arah: DebtDirection.piutang,
        nama: 'Budi',
        nomorWa: '081234567890',
        nominalTotal: 100000,
        tanggalPinjam: DateTime(2026, 12, 1),
        jatuhTempo: DateTime(2026, 12, 30),
        catatan: '',
        pengingatH3: true,
        pengingatH1: true,
        pengingatH0: true,
      ),
    );
    final notifikasi = FakeNotificationApi();
    notifikasi.tapPayload.value = id;
    final scheduler = FakeReminderScheduler();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          notificationServiceProvider.overrideWithValue(notifikasi),
          reminderSchedulerProvider.overrideWithValue(scheduler),
        ],
        child: KasbonApp(initialNotificationPayload: id),
      ),
    );
    await tester.pumpAndSettle();

    expect(scheduler.jumlahRescheduleAll, 1);
    expect(notifikasi.tapPayload.value, isNull);

    await tester.tap(find.bySemanticsLabel('Kembali'));
    await tester.pumpAndSettle();
    expect(find.byType(HomeScreen), findsOneWidget);

    await db.close();
  });
}
