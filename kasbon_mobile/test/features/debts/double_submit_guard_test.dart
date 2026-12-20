import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:kasbon_mobile/core/database/app_database.dart';
import 'package:kasbon_mobile/core/database/database_provider.dart';
import 'package:kasbon_mobile/features/debts/data/debt_repository.dart';
import 'package:kasbon_mobile/features/debts/data/payment_repository.dart';
import 'package:kasbon_mobile/features/debts/providers/debt_form_provider.dart';
import 'package:kasbon_mobile/features/debts/providers/payment_provider.dart';
import 'package:kasbon_mobile/models/debt_input.dart';
import 'package:kasbon_mobile/models/enums/debt_direction.dart';

void main() {
  test('submit form dua kali cepat hanya menyimpan satu catatan', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final container = ProviderContainer(
      overrides: [databaseProvider.overrideWithValue(db)],
    );
    addTearDown(container.dispose);

    final sub = container.listen(debtFormProvider(''), (_, _) {});
    addTearDown(sub.close);
    await container.read(debtFormProvider('').future);

    final notifier = container.read(debtFormProvider('').notifier);
    notifier.setNama('Budi');
    notifier.setNominal('50000');

    final results = await Future.wait([notifier.submit(), notifier.submit()]);
    final sukses = results.whereType<String>().toList();

    expect(sukses.length, 1);
    final rows = await db.select(db.debts).get();
    expect(rows.length, 1);
  });

  test('catat pembayaran dua kali cepat hanya menyimpan satu pembayaran', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = DebtRepository(db, PaymentRepository(db));
    final debtId = await repo.addDebt(
      DebtInput(
        arah: DebtDirection.piutang,
        nama: 'Budi',
        nomorWa: '',
        nominalTotal: 100000,
        tanggalPinjam: DateTime(2026, 12, 1),
        jatuhTempo: DateTime(2026, 12, 30),
        catatan: '',
        pengingatH3: false,
        pengingatH1: false,
        pengingatH0: false,
      ),
    );

    final container = ProviderContainer(
      overrides: [databaseProvider.overrideWithValue(db)],
    );
    addTearDown(container.dispose);

    final notifier = container.read(paymentActionProvider.notifier);
    final results = await Future.wait([
      notifier.catatPembayaran(debtId, 20000),
      notifier.catatPembayaran(debtId, 20000),
    ]);

    expect(results.where((e) => e == true).length, 1);
    final payments = await PaymentRepository(db).getByDebtId(debtId);
    expect(payments.length, 1);
  });
}
