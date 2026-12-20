import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:kasbon_mobile/core/database/app_database.dart';
import 'package:kasbon_mobile/core/database/database_provider.dart';
import 'package:kasbon_mobile/features/debts/data/debt_repository.dart';
import 'package:kasbon_mobile/features/debts/data/payment_repository.dart';
import 'package:kasbon_mobile/main.dart';
import 'package:kasbon_mobile/models/debt_input.dart';
import 'package:kasbon_mobile/models/enums/debt_direction.dart';
import 'package:kasbon_mobile/routes/app_router.dart';
import 'package:kasbon_mobile/routes/route_names.dart';

void main() {
  testWidgets('Detail 360dp nama/nominal panjang tidak overflow dan sheet keyboard-safe', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = DebtRepository(db, PaymentRepository(db));
    final id = await repo.addDebt(DebtInput(
      arah: DebtDirection.piutang,
      nama: 'Nama Sangat Panjang Sekali Untuk Pengujian Layout Detail',
      nomorWa: '081234567890',
      nominalTotal: 999999999,
      tanggalPinjam: DateTime(2026, 1, 1),
      jatuhTempo: DateTime(2026, 12, 31),
      catatan: 'Catatan panjang untuk memastikan layout tetap aman.',
      pengingatH3: true,
      pengingatH1: true,
      pengingatH0: true,
    ));

    final router = createAppRouter(initialLocation: RoutePaths.debtDetailPath(id));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: KasbonApp(router: router),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.textContaining('Nama Sangat Panjang'), findsOneWidget);

    // Buka sheet catat pembayaran dan simulasikan keyboard.
    await tester.tap(find.text('Catat pembayaran'));
    await tester.pumpAndSettle();
    expect(find.text('Simpan pembayaran'), findsOneWidget);

    tester.view.viewInsets = const FakeViewPadding(bottom: 320);
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('payment-nominal')), findsOneWidget);
    // tombol simpan tetap ada di tree (terlihat di dalam sheet scrollable)
    expect(find.text('Simpan pembayaran'), findsOneWidget);
    tester.view.resetViewInsets();
  });
}
