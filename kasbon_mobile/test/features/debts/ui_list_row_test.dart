import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:kasbon_mobile/core/theme/app_colors.dart';
import 'package:kasbon_mobile/core/utils/money_utils.dart';
import 'package:kasbon_mobile/widgets/ui_list_row.dart';
import 'package:kasbon_mobile/widgets/ui_status_pill.dart';

void main() {
  testWidgets('baris daftar nominal panjang tanpa overflow', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(20),
            child: UiListRow(
              nama: 'Budi Sangat Panjang Sekali Namanya',
              sekunder: 'Jatuh tempo 30 Des 2026',
              nominal: MoneyUtils.formatRupiah(12500000),
              nominalColor: AppColors.piutang,
              status: 'Aktif',
              statusTone: UiPillTone.aktif,
              progres: 0.4,
              onTap: () {},
            ),
          ),
        ),
      ),
    );

    expect(find.textContaining('Rp 12.500.000'), findsOneWidget);
    expect(find.text('Budi Sangat Panjang Sekali Namanya'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
