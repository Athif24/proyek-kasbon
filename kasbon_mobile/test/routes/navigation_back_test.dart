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

Future<String> _buatCatatan(AppDatabase db) {
  final repository = DebtRepository(db, PaymentRepository(db));
  return repository.addDebt(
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
}

void main() {
  testWidgets('Detail dari Beranda kembali ke Beranda saat Back', (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    final id = await _buatCatatan(db);
    final router = createAppRouter(initialLocation: RoutePaths.home);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: KasbonApp(router: router),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(HomeScreen), findsOneWidget);

    await tester.tap(find.text('Budi'));
    await tester.pumpAndSettle();
    expect(find.text('Catat pembayaran'), findsOneWidget);
    expect(router.state.uri.path, RoutePaths.debtDetailPath(id));

    await tester.tap(find.bySemanticsLabel('Kembali'));
    await tester.pumpAndSettle();
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.text('Catat pembayaran'), findsNothing);
    expect(router.state.uri.path, RoutePaths.home);

    await db.close();
  });

  testWidgets('Edit dari Detail kembali ke Detail saat Back', (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    final id = await _buatCatatan(db);
    final router = createAppRouter(initialLocation: RoutePaths.home);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: KasbonApp(router: router),
      ),
    );
    await tester.pumpAndSettle();
    router.push(RoutePaths.debtDetailPath(id));
    await tester.pumpAndSettle();
    expect(find.text('Catat pembayaran'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit catatan'));
    await tester.pumpAndSettle();
    expect(find.text('Ubah catatan'), findsOneWidget);

    // Form Tambah/Edit memakai tombol Tutup (bukan Kembali).
    await tester.tap(find.bySemanticsLabel('Tutup'));
    await tester.pumpAndSettle();
    expect(find.text('Catat pembayaran'), findsOneWidget);
    expect(find.text('Ubah catatan'), findsNothing);

    await db.close();
  });

  testWidgets('Hapus dari Detail kembali ke Beranda', (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    final id = await _buatCatatan(db);
    final router = createAppRouter(initialLocation: RoutePaths.home);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: KasbonApp(router: router),
      ),
    );
    await tester.pumpAndSettle();
    router.push(RoutePaths.debtDetailPath(id));
    await tester.pumpAndSettle();
    expect(find.text('Catat pembayaran'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hapus catatan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hapus'));
    await tester.pumpAndSettle();

    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.text('Catat pembayaran'), findsNothing);
    expect(find.text('Budi'), findsNothing);

    await db.close();
  });

  testWidgets('Bottom nav tampil di 4 tab dan berpindah tab menjaga state shell',
      (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    final router = createAppRouter(initialLocation: RoutePaths.home);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: KasbonApp(router: router),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('shell-fab-tambah')), findsOneWidget);
    // Navigasi pil menampilkan label hanya pada tab aktif; tab lain memakai
    // label semantik pada ikon dan dibedakan lewat key berikut.
    expect(find.byKey(const Key('shell-tab-beranda')), findsOneWidget);
    expect(find.byKey(const Key('shell-tab-daftar')), findsOneWidget);
    expect(find.byKey(const Key('shell-tab-statistik')), findsOneWidget);
    expect(find.byKey(const Key('shell-tab-profil')), findsOneWidget);

    await tester.tap(find.byKey(const Key('shell-tab-statistik')));
    await tester.pumpAndSettle();
    expect(router.state.uri.path, RoutePaths.stats);
    expect(find.byKey(const Key('shell-fab-tambah')), findsOneWidget);

    await tester.tap(find.byKey(const Key('shell-tab-profil')));
    await tester.pumpAndSettle();
    expect(router.state.uri.path, RoutePaths.profile);
    expect(find.byKey(const Key('shell-fab-tambah')), findsOneWidget);

    await tester.tap(find.byKey(const Key('shell-tab-daftar')));
    await tester.pumpAndSettle();
    expect(router.state.uri.path, RoutePaths.debts);
    expect(find.byKey(const Key('shell-fab-tambah')), findsOneWidget);

    await db.close();
  });

  testWidgets('Back sistem dari tab non-Beranda kembali ke Beranda', (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    final router = createAppRouter(initialLocation: RoutePaths.home);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: KasbonApp(router: router),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('shell-tab-statistik')));
    await tester.pumpAndSettle();
    expect(router.state.uri.path, RoutePaths.stats);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(router.state.uri.path, RoutePaths.home);
    expect(find.byType(HomeScreen), findsOneWidget);

    await db.close();
  });

  testWidgets('Layar push tidak menampilkan bottom nav shell', (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    final router = createAppRouter(initialLocation: RoutePaths.home);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: KasbonApp(router: router),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('shell-fab-tambah')));
    await tester.pumpAndSettle();

    expect(find.text('Catatan baru'), findsOneWidget);
    expect(find.byKey(const Key('shell-fab-tambah')), findsNothing);
    expect(router.state.uri.path, RoutePaths.debtForm);

    await db.close();
  });
}
