import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:kasbon_mobile/core/database/app_database.dart';
import 'package:kasbon_mobile/core/database/database_provider.dart';
import 'package:kasbon_mobile/main.dart';
import 'package:kasbon_mobile/routes/app_router.dart';
import 'package:kasbon_mobile/routes/route_names.dart';

void main() {
  testWidgets('alur tambah catatan menyimpan ke database lokal',
      (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    final router = createAppRouter(initialLocation: RoutePaths.debtForm);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: KasbonApp(router: router),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Tambah catatan'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('form-nominal')), '150000');
    await tester.enterText(find.byKey(const Key('form-nama')), 'Budi');
    await tester.drag(find.byType(ListView), const Offset(0, -800));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();

    final rows = await db.select(db.debts).get();
    expect(rows, hasLength(1));
    expect(rows.single.nama, 'Budi');
    expect(rows.single.nominalTotal, 150000);
    expect(find.text('Detail catatan'), findsOneWidget);

    await db.close();
  });
}
