import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/timezone.dart' as tz;

import 'package:kasbon_mobile/core/backup/backup_repository.dart';
import 'package:kasbon_mobile/core/database/app_database.dart';
import 'package:kasbon_mobile/core/database/database_provider.dart';
import 'package:kasbon_mobile/core/services/reminder_scheduler.dart';
import 'package:kasbon_mobile/core/settings/data/settings_repository.dart';
import 'package:kasbon_mobile/core/utils/date_utils.dart';
import 'package:kasbon_mobile/features/debts/data/debt_repository.dart';
import 'package:kasbon_mobile/features/debts/data/payment_repository.dart';
import 'package:kasbon_mobile/main.dart';
import 'package:kasbon_mobile/models/debt_input.dart';
import 'package:kasbon_mobile/models/enums/debt_direction.dart';
import 'package:kasbon_mobile/routes/app_router.dart';
import 'package:kasbon_mobile/routes/route_names.dart';

class _FakeScheduler implements ReminderSchedulerApi {
  @override
  Future<void> rescheduleDebt(String debtId, {tz.TZDateTime? now}) async {}

  @override
  Future<void> rescheduleAll({tz.TZDateTime? now}) async {}
}

DebtInput _input({
  required String nama,
  required DateTime jatuhTempo,
  DateTime? tanggalPinjam,
  int nominal = 100000,
}) {
  final today = DateUtilsApp.todayJakarta();
  return DebtInput(
    arah: DebtDirection.piutang,
    nama: nama,
    nomorWa: '081234567890',
    nominalTotal: nominal,
    tanggalPinjam: tanggalPinjam ?? today.subtract(const Duration(days: 30)),
    jatuhTempo: jatuhTempo,
    catatan: '',
    pengingatH3: true,
    pengingatH1: true,
    pengingatH0: true,
  );
}

Future<String> _tambahCatatan(
  AppDatabase db, {
  required String nama,
  DateTime? jatuhTempo,
  int nominal = 100000,
}) {
  return DebtRepository(db, PaymentRepository(db)).addDebt(
    _input(
      nama: nama,
      jatuhTempo: jatuhTempo ??
          DateUtilsApp.todayJakarta().add(const Duration(days: 10)),
      nominal: nominal,
    ),
  );
}

Future<void> _bukaPencarian(WidgetTester tester, router) async {
  router.push(RoutePaths.debtSearch);
  await tester.pumpAndSettle();
  expect(find.byKey(const Key('debt-search-field')), findsOneWidget);
}

void main() {
  setUp(() {
    // Test pemulihan memakai dua database memory sekaligus secara sengaja.
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  tearDown(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = false;
  });

  testWidgets('catatan baru langsung muncul di Pencarian tanpa restart',
      (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final router = createAppRouter(initialLocation: RoutePaths.home);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: KasbonApp(router: router),
      ),
    );
    await tester.pumpAndSettle();

    // Pencarian pernah dibuka saat DB kosong, lalu provider-nya ter-cache.
    await _bukaPencarian(tester, router);
    router.pop();
    await tester.pumpAndSettle();

    await _tambahCatatan(db, nama: 'Budi Sangat Panjang Sekali Namanya');
    await tester.pumpAndSettle();

    await _bukaPencarian(tester, router);
    await tester.enterText(
      find.byKey(const Key('debt-search-field')),
      'Budi',
    );
    await tester.pumpAndSettle();

    expect(find.text('Budi Sangat Panjang Sekali Namanya'), findsOneWidget);
    expect(find.text('1 hasil untuk "Budi"'), findsOneWidget);
  });

  testWidgets('Pencarian menampilkan Aktif, Terlambat, Lunas; soft delete tidak',
      (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = DebtRepository(db, PaymentRepository(db));
    final today = DateUtilsApp.todayJakarta();

    final idLunas = await _tambahCatatan(
      db,
      nama: 'Lunas Andi',
      jatuhTempo: today.add(const Duration(days: 7)),
    );
    await repo.markAsPaid(idLunas);
    await _tambahCatatan(
      db,
      nama: 'Terlambat Sari',
      jatuhTempo: today.subtract(const Duration(days: 5)),
    );
    await _tambahCatatan(
      db,
      nama: 'Aktif Budi',
      jatuhTempo: today.add(const Duration(days: 5)),
    );
    final idHapus = await _tambahCatatan(db, nama: 'Hapus Rina');
    await repo.softDeleteDebt(idHapus);

    final router = createAppRouter(initialLocation: RoutePaths.home);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: KasbonApp(router: router),
      ),
    );
    await tester.pumpAndSettle();
    await _bukaPencarian(tester, router);

    expect(find.text('Aktif Budi'), findsOneWidget);
    expect(find.text('Terlambat Sari'), findsOneWidget);
    expect(find.text('Lunas Andi'), findsOneWidget);
    expect(find.text('Hapus Rina'), findsNothing);
    expect(find.text('Terlambat'), findsWidgets);
    expect(find.text('Lunas'), findsWidgets);
    expect(find.text('3 catatan'), findsOneWidget);

    expect(find.text('Cari catatan'), findsNothing);
    expect(find.byKey(const Key('debt-search-clear')), findsNothing);
    await tester.enterText(
      find.byKey(const Key('debt-search-field')),
      'Budi',
    );
    await tester.pumpAndSettle();
    expect(find.text('1 hasil untuk "Budi"'), findsOneWidget);
    expect(find.byKey(const Key('debt-search-clear')), findsOneWidget);

    await tester.tap(find.byKey(const Key('debt-search-clear')));
    await tester.pumpAndSettle();
    expect(find.text('3 catatan'), findsOneWidget);
    expect(find.byKey(const Key('debt-search-clear')), findsNothing);
  });

  testWidgets('ubah nama dan hapus langsung tercermin di Pencarian',
      (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = DebtRepository(db, PaymentRepository(db));
    final router = createAppRouter(initialLocation: RoutePaths.home);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: KasbonApp(router: router),
      ),
    );
    await tester.pumpAndSettle();
    await _bukaPencarian(tester, router);

    final id = await _tambahCatatan(db, nama: 'Nama Lama');
    await tester.pumpAndSettle();
    expect(find.text('Nama Lama'), findsOneWidget);

    await repo.updateDebt(
      id,
      _input(
        nama: 'Nama Baru',
        jatuhTempo: DateUtilsApp.todayJakarta().add(const Duration(days: 12)),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Nama Lama'), findsNothing);
    expect(find.text('Nama Baru'), findsOneWidget);

    await repo.softDeleteDebt(id);
    await tester.pumpAndSettle();
    expect(find.text('Nama Baru'), findsNothing);
  });

  testWidgets('bayar sampai lunas mengubah status di Pencarian', (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = DebtRepository(db, PaymentRepository(db));
    final router = createAppRouter(initialLocation: RoutePaths.home);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: KasbonApp(router: router),
      ),
    );
    await tester.pumpAndSettle();
    await _bukaPencarian(tester, router);

    final id = await _tambahCatatan(db, nama: 'Budi Bayar');
    await tester.pumpAndSettle();
    expect(find.text('Aktif'), findsOneWidget);

    await repo.markAsPaid(id);
    await tester.pumpAndSettle();
    expect(find.text('Lunas'), findsOneWidget);
    expect(find.text('Aktif'), findsNothing);
  });

  testWidgets('pulihkan dari cadangan membuat catatan muncul di Pencarian',
      (tester) async {
    final sumber = AppDatabase(NativeDatabase.memory());
    final tujuan = AppDatabase(NativeDatabase.memory());
    addTearDown(sumber.close);
    addTearDown(tujuan.close);

    await _tambahCatatan(sumber, nama: 'Budi Pulihkan');
    final data = await BackupRepository(
      sumber,
      SettingsRepository(sumber),
      _FakeScheduler(),
    ).kumpulkanData();

    final router = createAppRouter(initialLocation: RoutePaths.home);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(tujuan)],
        child: KasbonApp(router: router),
      ),
    );
    await tester.pumpAndSettle();
    await _bukaPencarian(tester, router);
    expect(find.text('Budi Pulihkan'), findsNothing);

    await BackupRepository(
      tujuan,
      SettingsRepository(tujuan),
      _FakeScheduler(),
    ).pulihkan(data);
    await tester.pumpAndSettle();

    expect(find.text('Budi Pulihkan'), findsOneWidget);
  });
}
