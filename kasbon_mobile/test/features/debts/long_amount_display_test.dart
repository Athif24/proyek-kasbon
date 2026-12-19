import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:kasbon_mobile/core/database/app_database.dart';
import 'package:kasbon_mobile/core/database/database_provider.dart';
import 'package:kasbon_mobile/features/debts/data/debt_repository.dart';
import 'package:kasbon_mobile/features/debts/data/payment_repository.dart';
import 'package:kasbon_mobile/features/debts/screens/debt_detail_screen.dart';
import 'package:kasbon_mobile/features/debts/screens/debt_list_screen.dart';
import 'package:kasbon_mobile/features/home/screens/home_screen.dart';
import 'package:kasbon_mobile/models/debt_input.dart';
import 'package:kasbon_mobile/models/enums/debt_direction.dart';

Future<void> _seed(AppDatabase db) async {
  final repo = DebtRepository(db, PaymentRepository(db));
  await repo.addDebt(
    DebtInput(
      arah: DebtDirection.piutang,
      nama: 'Budi Sangat Panjang Sekali Namanya',
      nomorWa: '081234567890',
      nominalTotal: 12500000,
      tanggalPinjam: DateTime(2026, 12, 1),
      jatuhTempo: DateTime(2026, 12, 30),
      catatan: 'catatan',
      pengingatH3: true,
      pengingatH1: true,
      pengingatH0: true,
    ),
  );
}

void main() {
  testWidgets('Beranda menampilkan nominal panjang tanpa overflow', (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await _seed(db);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: const MaterialApp(home: HomeScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Rp 12.500.000'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Daftar menampilkan nominal panjang tanpa overflow', (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await _seed(db);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: const MaterialApp(home: DebtListScreen()),
      ),
    );
    await tester.pumpAndSettle();
    // Tab Piutang
    await tester.tap(find.text('Piutang'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Rp 12.500.000'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Detail menampilkan nominal panjang tanpa overflow', (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = DebtRepository(db, PaymentRepository(db));
    final id = await repo.addDebt(
      DebtInput(
        arah: DebtDirection.piutang,
        nama: 'Budi',
        nomorWa: '081234567890',
        nominalTotal: 12500000,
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
        child: MaterialApp(home: DebtDetailScreen(debtId: id)),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Rp 12.500.000'), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
