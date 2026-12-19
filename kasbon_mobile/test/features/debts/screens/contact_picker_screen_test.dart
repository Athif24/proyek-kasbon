import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:kasbon_mobile/core/database/app_database.dart';
import 'package:kasbon_mobile/core/database/database_provider.dart';
import 'package:kasbon_mobile/core/services/contact_api.dart';
import 'package:kasbon_mobile/core/services/service_providers.dart';
import 'package:kasbon_mobile/main.dart';
import 'package:kasbon_mobile/routes/app_router.dart';
import 'package:kasbon_mobile/routes/route_names.dart';

class FakeContactService implements ContactApi {
  @override
  Future<bool> requestPermission() async => true;

  @override
  Future<List<ContactInfo>> cari(String query) async {
    if (query.isEmpty) return const [];
    return const [
      ContactInfo(nama: 'Budi Santoso', nomor: '6281234567890'),
      ContactInfo(nama: 'Andi', nomor: '6281987654321'),
    ];
  }
}

void main() {
  testWidgets('pilih kontak mengisi nama dan nomor ternormalisasi', (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    final router = createAppRouter(initialLocation: RoutePaths.debtForm);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          contactServiceProvider.overrideWithValue(FakeContactService()),
        ],
        child: KasbonApp(router: router),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('form-kontak')));
    await tester.pumpAndSettle();
    expect(find.text('Pilih kontak'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('contact-search')), 'Budi');
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('contact-6281234567890')), findsOneWidget);

    await tester.tap(find.byKey(const Key('contact-6281234567890')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('contact-pakai')));
    await tester.pumpAndSettle();

    expect(find.text('Tambah catatan'), findsOneWidget);
    expect(
      tester.widget<TextFormField>(find.byKey(const Key('form-nama')))
          .controller
          ?.text,
      'Budi Santoso',
    );
    expect(
      tester.widget<TextFormField>(find.byKey(const Key('form-nomor-wa')))
          .controller
          ?.text,
      '6281234567890',
    );

    await db.close();
  });

  testWidgets('Back dari Pilih kontak kembali ke form', (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    final router = createAppRouter(initialLocation: RoutePaths.debtForm);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          contactServiceProvider.overrideWithValue(FakeContactService()),
        ],
        child: KasbonApp(router: router),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('form-kontak')));
    await tester.pumpAndSettle();
    expect(find.text('Pilih kontak'), findsOneWidget);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('Tambah catatan'), findsOneWidget);
    expect(find.text('Pilih kontak'), findsNothing);

    await db.close();
  });
}
