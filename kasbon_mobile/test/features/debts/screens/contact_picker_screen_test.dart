import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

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
    return const [
      ContactInfo(nama: 'Budi Santoso', nomor: '6281234567890'),
      ContactInfo(nama: 'Andi', nomor: '6281987654321'),
    ];
  }
}

void main() {
  testWidgets('pilih kontak mengisi nama dan nomor ternormalisasi', (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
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
    // Daftar kontak langsung tampil tanpa harus mengetik.
    expect(find.byKey(const Key('contact-6281234567890')), findsOneWidget);
    expect(find.byKey(const Key('contact-6281987654321')), findsOneWidget);

    await tester.enterText(find.byKey(const Key('contact-search')), 'bud');
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('contact-6281234567890')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('contact-pakai')));
    await tester.pumpAndSettle();

    // Nama adalah TextField (key langsung di TextField). Nomor WA adalah UiField
    // (key di UiField, TextFormField di dalamnya).
    final namaField = tester.widget<TextField>(find.byKey(const Key('form-nama')));
    expect(namaField.controller?.text, 'Budi Santoso');

    final nomorField = tester.widget<TextFormField>(
      find.descendant(of: find.byKey(const Key('form-nomor-wa')), matching: find.byType(TextFormField)),
    );
    expect(nomorField.controller?.text, '6281234567890');
  });

  testWidgets('Pilih Kontak 360dp tidak overflow', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final router = createAppRouter(initialLocation: RoutePaths.contactPicker);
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
    expect(tester.takeException(), isNull);

    await tester.enterText(find.byKey(const Key('contact-search')), 'bud');
    await tester.pumpAndSettle();
    expect(find.text('Budi Santoso'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
