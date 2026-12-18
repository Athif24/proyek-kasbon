import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:kasbon_mobile/core/database/app_database.dart';
import 'package:kasbon_mobile/core/database/database_provider.dart';
import 'package:kasbon_mobile/main.dart';

void main() {
  testWidgets('Splash mengecek database lalu menampilkan Beranda',
      (tester) async {
    final db = AppDatabase(NativeDatabase.memory());

    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: const KasbonApp(),
      ),
    );
    await tester.pump();

    expect(find.text('Pengingat hutang & piutang'), findsOneWidget);

    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();

    expect(find.text('Saldo bersih'), findsOneWidget);
    await db.close();
  });
}
