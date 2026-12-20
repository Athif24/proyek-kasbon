import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:kasbon_mobile/core/database/app_database.dart';
import 'package:kasbon_mobile/core/database/database_provider.dart';
import 'package:kasbon_mobile/core/utils/date_utils.dart';
import 'package:kasbon_mobile/core/utils/money_utils.dart';
import 'package:kasbon_mobile/features/debts/screens/debt_search_screen.dart';
import 'package:kasbon_mobile/features/debts/widgets/debt_filter_bar.dart';
import 'package:kasbon_mobile/features/debts/widgets/debt_list_item.dart';
import 'package:kasbon_mobile/models/debt.dart';
import 'package:kasbon_mobile/models/debt_with_payments.dart';
import 'package:kasbon_mobile/models/enums/debt_direction.dart';
import 'package:kasbon_mobile/models/enums/debt_filter.dart';
import 'package:kasbon_mobile/models/enums/debt_status.dart';
import 'package:kasbon_mobile/widgets/ui_card.dart';
import 'package:kasbon_mobile/widgets/ui_status_pill.dart';

void _setUkuran360(WidgetTester tester) {
  tester.view.physicalSize = const Size(360, 640);
  tester.view.devicePixelRatio = 1;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}

DebtWithPayments _item({required String nama, int totalBayar = 0}) {
  final jatuhTempo = DateUtilsApp.todayJakarta().add(const Duration(days: 5));
  final tanggal = DateUtilsApp.toIsoDate(jatuhTempo);
  final nominal = 100000;
  return DebtWithPayments(
    debt: Debt(
      id: 'd1',
      arah: DebtDirection.piutang,
      nama: nama,
      nomorWa: null,
      nominalTotal: nominal,
      tanggalPinjam: DateUtilsApp.toIsoDate(
        DateUtilsApp.todayJakarta().subtract(const Duration(days: 10)),
      ),
      jatuhTempo: tanggal,
      catatan: null,
      pengingatH3: true,
      pengingatH1: true,
      pengingatH0: true,
      createdAt: '',
      updatedAt: '',
      deletedAt: null,
      isDirty: false,
    ),
    payments: const [],
    totalBayar: totalBayar,
    sisa: nominal - totalBayar,
    status: totalBayar >= nominal ? DebtStatus.lunas : DebtStatus.aktif,
    progres: totalBayar / nominal,
  );
}

void main() {
  testWidgets('tiga chip filter Daftar muat satu baris di 360 dp',
      (tester) async {
    _setUkuran360(tester);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: DebtFilterBar(
              selected: DebtFilter.values.first,
              onChanged: (_) {},
            ),
          ),
        ),
      ),
    );

    final keys = [
      'debt-filter-belumLunas',
      'debt-filter-terlambat',
      'debt-filter-lunas',
    ];
    final rects = [
      for (final key in keys) tester.getRect(find.byKey(Key(key))),
    ];
    expect(rects.map((r) => r.top).toSet().length, 1);
    expect(rects.last.right, lessThan(340));
    expect(tester.takeException(), isNull);
  });

  testWidgets('tiga chip filter Pencarian muat satu baris di 360 dp',
      (tester) async {
    _setUkuran360(tester);
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: const MaterialApp(home: DebtSearchScreen()),
      ),
    );
    await tester.pumpAndSettle();

    final rects = [
      for (final key in [
        'search-filter-semua',
        'search-filter-hutangSaya',
        'search-filter-piutang',
      ])
        tester.getRect(find.byKey(Key(key))),
    ];
    expect(rects.map((r) => r.top).toSet().length, 1);
    expect(rects.last.right, lessThan(340));
    expect(tester.takeException(), isNull);
  });

  testWidgets('baris daftar nama normal dan tanggal tidak terpotong',
      (tester) async {
    _setUkuran360(tester);
    final item = _item(nama: 'Budi');
    final tanggal = DateUtilsApp.formatIsoDateShort(item.debt.jatuhTempo);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(20),
            child: DebtListItem(item: item),
          ),
        ),
      ),
    );

    expect(find.text('Budi'), findsOneWidget);
    expect(find.text('$tanggal · belum dibayar'), findsOneWidget);
    expect(tester.getRect(find.text('Budi')).width, greaterThan(0));
    expect(
      tester.getRect(find.text('$tanggal · belum dibayar')).right,
      lessThan(340),
    );

    final trailing = tester.getRect(find.byKey(const Key('ui-list-row-trailing')));
    final card = tester.getRect(find.byType(UiCard).first);
    expect(trailing.width, lessThanOrEqualTo(card.width * 0.4 + 1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('baris lunas hanya menampilkan tanggal', (tester) async {
    final item = _item(nama: 'Budi Lunas', totalBayar: 100000);
    final tanggal = DateUtilsApp.formatIsoDateShort(item.debt.jatuhTempo);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: DebtListItem(item: item)),
      ),
    );

    expect(find.text(tanggal), findsOneWidget);
    expect(find.textContaining('terbayar'), findsNothing);
    expect(find.textContaining('belum dibayar'), findsNothing);
    expect(
      find.byWidgetPredicate(
        (w) => w is UiStatusPill && w.label == 'Lunas',
      ),
      findsOneWidget,
    );
    expect(
      find.text(MoneyUtils.formatRupiah(0)),
      findsOneWidget,
    );
  });
}
