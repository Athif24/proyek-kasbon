import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:kasbon_mobile/core/database/app_database.dart';
import 'package:kasbon_mobile/core/utils/date_utils.dart';
import 'package:kasbon_mobile/features/debts/data/debt_repository.dart';
import 'package:kasbon_mobile/features/debts/data/payment_repository.dart';
import 'package:kasbon_mobile/models/debt_input.dart';
import 'package:kasbon_mobile/models/enums/debt_direction.dart';
import 'package:kasbon_mobile/models/enums/debt_filter.dart';
import 'package:kasbon_mobile/models/enums/debt_status.dart';

void main() {
  late AppDatabase db;
  late PaymentRepository paymentRepository;
  late DebtRepository repository;

  final today = DateTime(2026, 12, 18);

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    paymentRepository = PaymentRepository(db);
    repository = DebtRepository(db, paymentRepository);
  });

  tearDown(() async {
    await db.close();
  });

  DebtInput input({
    DebtDirection arah = DebtDirection.hutangSaya,
    String nama = 'Budi',
    int nominal = 100000,
    DateTime? tanggalPinjam,
    DateTime? jatuhTempo,
  }) {
    return DebtInput(
      arah: arah,
      nama: nama,
      nomorWa: '081234567890',
      nominalTotal: nominal,
      tanggalPinjam: tanggalPinjam ?? DateTime(2026, 12, 1),
      jatuhTempo: jatuhTempo ?? DateTime(2026, 12, 20),
      catatan: '',
      pengingatH3: true,
      pengingatH1: true,
      pengingatH0: true,
    );
  }

  test('sisa dihitung dari total dikurangi pembayaran aktif', () async {
    final id = await repository.addDebt(input());
    expect(
      RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$')
          .hasMatch(id),
      isTrue,
    );

    await paymentRepository.addPayment(
      debtId: id,
      nominal: 25000,
      tanggal: DateUtilsApp.toIsoDate(today),
    );

    final item = await repository.getById(id, today: today);
    expect(item?.totalBayar, 25000);
    expect(item?.sisa, 75000);
    expect(item?.status, DebtStatus.aktif);
    expect(item?.debt.nomorWa, '6281234567890');
  });

  test('status Terlambat mulai setelah jatuh tempo dan Lunas saat sisa 0',
      () async {
    final id = await repository.addDebt(
      input(jatuhTempo: DateTime(2026, 12, 17)),
    );

    var item = await repository.getById(id, today: today);
    expect(item?.status, DebtStatus.terlambat);

    await paymentRepository.addPayment(
      debtId: id,
      nominal: 100000,
      tanggal: DateUtilsApp.toIsoDate(today),
    );
    item = await repository.getById(id, today: today);
    expect(item?.sisa, 0);
    expect(item?.status, DebtStatus.lunas);
  });

  test('hapus catatan melakukan soft delete catatan dan pembayarannya', () async {
    final id = await repository.addDebt(input());
    await paymentRepository.addPayment(
      debtId: id,
      nominal: 10000,
      tanggal: DateUtilsApp.toIsoDate(today),
    );

    await repository.softDeleteDebt(id);

    expect(await repository.getById(id, today: today), isNull);
    expect(await paymentRepository.getByDebtId(id), isEmpty);

    final debtRows = await db.select(db.debts).get();
    final paymentRows = await db.select(db.payments).get();
    expect(debtRows.single.deletedAt, isNotNull);
    expect(debtRows.single.isDirty, isTrue);
    expect(paymentRows.single.deletedAt, isNotNull);
    expect(paymentRows.single.isDirty, isTrue);
  });

  test('tandai lunas membuat pembayaran sebesar sisa pada hari ini', () async {
    final id = await repository.addDebt(input());
    await paymentRepository.addPayment(
      debtId: id,
      nominal: 40000,
      tanggal: DateUtilsApp.toIsoDate(today),
    );

    await repository.markAsPaid(id, today: today);

    final item = await repository.getById(id, today: today);
    final payments = await paymentRepository.getByDebtId(id);
    expect(item?.sisa, 0);
    expect(item?.status, DebtStatus.lunas);
    expect(payments.length, 2);
    expect(payments.first.nominal, 60000);
    expect(payments.first.tanggal, '2026-12-18');
  });

  test('filter daftar sesuai arah dan status', () async {
    final hutang = await repository.addDebt(
      input(arah: DebtDirection.hutangSaya, nama: 'Andi'),
    );
    final piutangAktif = await repository.addDebt(
      input(
        arah: DebtDirection.piutang,
        nama: 'Sari',
        jatuhTempo: DateTime(2026, 12, 25),
      ),
    );
    final piutangTerlambat = await repository.addDebt(
      input(
        arah: DebtDirection.piutang,
        nama: 'Rudi',
        jatuhTempo: DateTime(2026, 12, 10),
      ),
    );

    final belumLunas = await repository.getDebts(
      arah: DebtDirection.piutang,
      filter: DebtFilter.belumLunas,
      today: today,
    );
    expect(belumLunas.map((e) => e.debt.id), contains(piutangAktif));
    expect(belumLunas.map((e) => e.debt.id), contains(piutangTerlambat));
    expect(belumLunas.map((e) => e.debt.id), isNot(contains(hutang)));

    final terlambat = await repository.getDebts(
      arah: DebtDirection.piutang,
      filter: DebtFilter.terlambat,
      today: today,
    );
    expect(terlambat.map((e) => e.debt.id), [piutangTerlambat]);
  });

  test('ringkasan Beranda = piutang dikurangi hutang saya', () async {
    await repository.addDebt(
      input(arah: DebtDirection.piutang, nama: 'Sari', nominal: 800000),
    );
    await repository.addDebt(
      input(arah: DebtDirection.hutangSaya, nama: 'Andi', nominal: 300000),
    );
    final idPiutang = (await repository.getDebts(
      arah: DebtDirection.piutang,
      filter: DebtFilter.belumLunas,
      today: today,
    )).single.debt.id;
    await paymentRepository.addPayment(
      debtId: idPiutang,
      nominal: 200000,
      tanggal: DateUtilsApp.toIsoDate(today),
    );

    final summary = await repository.getHomeSummary(today: today);
    expect(summary.totalPiutang, 600000);
    expect(summary.totalHutang, 300000);
    expect(summary.saldoBersih, 300000);
  });
}
