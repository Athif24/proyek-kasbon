import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:kasbon_mobile/widgets/pill_nav_bar.dart';

Finder _label(String value) => find.byWidgetPredicate(
      (widget) => widget is Semantics && widget.properties.label == value,
    );

void main() {
  testWidgets('navigasi pil punya tab aktif, label semantik, dan tombol tambah',
      (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    var index = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => PillNavBar(
              currentIndex: index,
              onTap: (i) => setState(() => index = i),
              onAdd: () {},
            ),
          ),
        ),
      ),
    );

    for (final label in ['Beranda', 'Daftar', 'Statistik', 'Profil']) {
      expect(_label(label), findsOneWidget);
      expect(
        find.byKey(Key('shell-tab-${label.toLowerCase()}')),
        findsOneWidget,
      );
    }
    expect(_label('Tambah catatan'), findsOneWidget);
    expect(find.byKey(const Key('shell-fab-tambah')), findsOneWidget);

    // Hanya tab aktif yang menampilkan label teks; tab lain ikon saja.
    expect(find.text('Beranda'), findsOneWidget);
    expect(find.text('Daftar'), findsNothing);

    await tester.tap(find.byKey(const Key('shell-tab-daftar')));
    await tester.pump();

    expect(index, 1);
    expect(find.text('Daftar'), findsOneWidget);
    expect(find.text('Beranda'), findsNothing);

    // Kapsul aktif selebar isi, bukan selebar slot; jarak ke "+" minimal 8 dp.
    final kapsul = tester.getRect(find.byKey(const Key('shell-tab-daftar')));
    final tombolPlus = tester.getRect(find.byKey(const Key('shell-fab-tambah')));
    final nav = tester.getRect(find.byType(PillNavBar));
    expect(kapsul.width, lessThan(nav.width / 2));
    expect(tombolPlus.left - kapsul.right, greaterThanOrEqualTo(8));
  });
}
