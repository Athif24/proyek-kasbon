import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:kasbon_mobile/core/database/app_database.dart';
import 'package:kasbon_mobile/core/database/database_provider.dart';
import 'package:kasbon_mobile/core/utils/stats_utils.dart';
import 'package:kasbon_mobile/features/debts/data/debt_repository.dart';
import 'package:kasbon_mobile/features/debts/data/payment_repository.dart';
import 'package:kasbon_mobile/features/stats/providers/stats_provider.dart';
import 'package:kasbon_mobile/features/stats/screens/stats_screen.dart';
import 'package:kasbon_mobile/models/debt_input.dart';
import 'package:kasbon_mobile/models/enums/debt_direction.dart';

void main() {
  testWidgets('Statistik kosong menampilkan empty state', (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: const MaterialApp(home: StatsScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Statistik'), findsOneWidget);
    expect(find.byKey(const Key('stats-empty')), findsOneWidget);
    expect(find.textContaining('Belum ada catatan'), findsOneWidget);
  });

  testWidgets('Statistik berisi menampilkan kartu dan daftar paling lama',
      (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final payments = PaymentRepository(db);
    final repository = DebtRepository(db, payments);
    final id = await repository.addDebt(
      DebtInput(
        arah: DebtDirection.piutang,
        nama: 'Budi',
        nomorWa: '081234567890',
        nominalTotal: 100000,
        tanggalPinjam: DateTime(2026, 12, 1),
        jatuhTempo: DateTime(2026, 12, 25),
        catatan: '',
        pengingatH3: true,
        pengingatH1: true,
        pengingatH0: true,
      ),
    );
    await payments.addPayment(
      debtId: id,
      nominal: 25000,
      tanggal: '2026-12-18',
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          statsPeriodProvider.overrideWith((ref) => StatsPeriod.tahun),
        ],
        child: const MaterialApp(home: StatsScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('stats-diterima')), findsOneWidget);
    expect(find.byKey(const Key('stats-dibayar')), findsOneWidget);
    expect(find.byKey(const Key('stats-sisa-piutang')), findsOneWidget);
    expect(find.byKey(const Key('stats-sisa-bar')), findsOneWidget);
    expect(find.text('Pembayaran tepat waktu'), findsOneWidget);
    expect(find.text('Paling lama belum lunas'), findsOneWidget);
    expect(find.text('Budi'), findsWidgets);
    expect(find.text('Rp 25.000'), findsWidgets);
    expect(find.byKey(const Key('stats-period-minggu')), findsOneWidget);
    expect(find.byKey(const Key('stats-period-bulan')), findsOneWidget);
    expect(find.byKey(const Key('stats-period-tahun')), findsOneWidget);
  });
}
