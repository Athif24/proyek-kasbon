import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:kasbon_mobile/core/database/app_database.dart';
import 'package:kasbon_mobile/core/database/database_provider.dart';
import 'package:kasbon_mobile/features/debts/data/debt_repository.dart';
import 'package:kasbon_mobile/features/debts/data/payment_repository.dart';
import 'package:kasbon_mobile/features/home/screens/home_screen.dart';
import 'package:kasbon_mobile/main.dart';
import 'package:kasbon_mobile/models/debt_input.dart';
import 'package:kasbon_mobile/models/enums/debt_direction.dart';
import 'package:kasbon_mobile/routes/app_router.dart';
import 'package:kasbon_mobile/routes/route_names.dart';

void main() {
  testWidgets('alur tambah catatan menyimpan ke database lokal', (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    final router = createAppRouter(initialLocation: RoutePaths.home);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: KasbonApp(router: router),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(HomeScreen), findsOneWidget);

    router.push(RoutePaths.debtForm);
    await tester.pumpAndSettle();
    expect(find.text('Catatan baru'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('form-nominal')), '150000');
    await tester.enterText(find.byKey(const Key('form-nama')), 'Budi');
    await tester.drag(find.byType(SingleChildScrollView).first, const Offset(0, -400));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('form-simpan')));
    await tester.pumpAndSettle();

    final rows = await db.select(db.debts).get();
    expect(rows, hasLength(1));
    expect(rows.single.nama, 'Budi');
    expect(rows.single.nominalTotal, 150000);

    expect(find.text('Detail catatan'), findsNothing);
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.text('Budi'), findsOneWidget);

    await db.close();
  });

  testWidgets('form Tambah baru tidak membawa data simpanan sebelumnya', (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    final router = createAppRouter(initialLocation: RoutePaths.home);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: KasbonApp(router: router),
      ),
    );
    await tester.pumpAndSettle();

    router.push(RoutePaths.debtForm);
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('form-nominal')), '150000');
    await tester.enterText(find.byKey(const Key('form-nama')), 'Budi');
    await tester.drag(find.byType(SingleChildScrollView).first, const Offset(0, -400));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('form-simpan')));
    await tester.pumpAndSettle();
    expect(find.byType(HomeScreen), findsOneWidget);

    router.push(RoutePaths.debtForm);
    await tester.pumpAndSettle();
    expect(find.text('Catatan baru'), findsOneWidget);
    expect(tester.widget<TextField>(find.byKey(const Key('form-nama'))).controller?.text, isEmpty);
    expect(tester.widget<TextField>(find.byKey(const Key('form-nominal'))).controller?.text, isEmpty);

    await db.close();
  });

  testWidgets('field Nomor WhatsApp tampil di kedua mode', (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final router = createAppRouter(initialLocation: RoutePaths.debtForm);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: KasbonApp(router: router),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('form-nomor-wa')), findsOneWidget);
    await tester.tap(find.text('Orang berhutang'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('form-nomor-wa')), findsOneWidget);
  });

  testWidgets('form Tambah kosong setelah Tutup tanpa menyimpan', (tester) async {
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

    router.push(RoutePaths.debtForm);
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('form-nama')), 'Budi');
    await tester.enterText(
      find.byKey(const Key('form-nomor-wa')),
      '081234567890',
    );

    await tester.tap(find.bySemanticsLabel('Tutup'));
    await tester.pumpAndSettle();
    expect(find.byType(HomeScreen), findsOneWidget);

    router.push(RoutePaths.debtForm);
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(find.byKey(const Key('form-nama'))).controller?.text,
      isEmpty,
    );
    expect(
      tester.widget<TextFormField>(
        find.descendant(
          of: find.byKey(const Key('form-nomor-wa')),
          matching: find.byType(TextFormField),
        ),
      ).controller?.text,
      isEmpty,
    );
  });

  testWidgets('Edit tanpa simpan memuat ulang data dari database', (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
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
    final router = createAppRouter(initialLocation: RoutePaths.home);
    final lokasi =
        Uri(path: RoutePaths.debtForm, queryParameters: {'id': id}).toString();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: KasbonApp(router: router),
      ),
    );
    await tester.pumpAndSettle();

    router.push(lokasi);
    await tester.pumpAndSettle();
    expect(find.text('Ubah catatan'), findsOneWidget);
    expect(
      tester.widget<TextField>(find.byKey(const Key('form-nama'))).controller?.text,
      'Budi',
    );

    await tester.enterText(find.byKey(const Key('form-nama')), 'Budi Ubah');
    await tester.tap(find.bySemanticsLabel('Tutup'));
    await tester.pumpAndSettle();

    router.push(lokasi);
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(find.byKey(const Key('form-nama'))).controller?.text,
      'Budi',
    );
  });

  testWidgets('form 360dp tidak overflow, tombol Kontak di dalam field Nama, chip pengingat satu baris', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final router = createAppRouter(initialLocation: RoutePaths.debtForm);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: KasbonApp(router: router),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('form-nama')), findsOneWidget);
    expect(find.byKey(const Key('form-kontak')), findsOneWidget);

    // Tombol Kontak berada di dalam area field Nama (posisi kanan field, bukan di bawah).
    final namaRect = tester.getRect(find.byKey(const Key('form-nama')));
    final kontakRect = tester.getRect(find.byKey(const Key('form-kontak')));
    expect(kontakRect.left, greaterThan(namaRect.left));
    expect(kontakRect.right, lessThanOrEqualTo(namaRect.right + 1));
    expect(kontakRect.top, greaterThanOrEqualTo(namaRect.top - 2));
    expect(kontakRect.bottom, lessThanOrEqualTo(namaRect.bottom + 2));

    // Chip pengingat satu baris.
    final h3 = tester.getRect(find.text('H-3'));
    final h1 = tester.getRect(find.text('H-1'));
    final h0 = tester.getRect(find.text('Hari H'));
    expect((h3.top - h1.top).abs(), lessThan(4));
    expect((h1.top - h0.top).abs(), lessThan(4));

    // Simulasi keyboard (viewInsets) - tombol simpan tetap terlihat & tidak overflow.
    tester.view.viewInsets = const FakeViewPadding(bottom: 320);
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('form-simpan')), findsOneWidget);
    tester.view.resetViewInsets();
  });
}
