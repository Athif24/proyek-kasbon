import 'package:flutter_test/flutter_test.dart';

import 'package:kasbon_mobile/core/utils/stats_utils.dart';
import 'package:kasbon_mobile/models/debt.dart';
import 'package:kasbon_mobile/models/debt_with_payments.dart';
import 'package:kasbon_mobile/models/enums/debt_direction.dart';
import 'package:kasbon_mobile/models/enums/debt_status.dart';
import 'package:kasbon_mobile/models/payment.dart';

DebtWithPayments _item({
  required String id,
  DebtDirection arah = DebtDirection.piutang,
  String tanggalPinjam = '2026-12-01',
  String jatuhTempo = '2026-12-20',
  int nominalTotal = 100000,
  int sisa = 0,
  DebtStatus status = DebtStatus.lunas,
  List<Payment> payments = const [],
  String? deletedAt,
}) {
  return DebtWithPayments(
    debt: Debt(
      id: id,
      arah: arah,
      nama: 'Budi',
      nomorWa: null,
      nominalTotal: nominalTotal,
      tanggalPinjam: tanggalPinjam,
      jatuhTempo: jatuhTempo,
      catatan: null,
      pengingatH3: true,
      pengingatH1: true,
      pengingatH0: true,
      createdAt: '2026-12-01T00:00:00.000Z',
      updatedAt: '2026-12-01T00:00:00.000Z',
      deletedAt: deletedAt,
      isDirty: false,
    ),
    payments: payments,
    totalBayar: nominalTotal - sisa,
    sisa: sisa,
    status: status,
    progres: 0,
  );
}

Payment _bayar(String tanggal, {String? deletedAt, String id = 'p'}) => Payment(
      id: id,
      debtId: 'd',
      nominal: 25000,
      tanggal: tanggal,
      createdAt: '2026-12-01T00:00:00.000Z',
      updatedAt: '2026-12-01T00:00:00.000Z',
      deletedAt: deletedAt,
      isDirty: false,
    );

void main() {
  group('batas periode Asia/Jakarta', () {
    test('Minggu Senin sampai Minggu berjalan', () {
      final range = StatsUtils.range(
        StatsPeriod.minggu,
        DateTime(2026, 12, 19),
      );
      expect(range.start, DateTime(2026, 12, 14));
      expect(range.endExclusive, DateTime(2026, 12, 21));
      expect(range.contains(DateTime(2026, 12, 14)), isTrue);
      expect(range.contains(DateTime(2026, 12, 20)), isTrue);
      expect(range.contains(DateTime(2026, 12, 21)), isFalse);
    });

    test('Bulan menyeberang ke tahun berikutnya', () {
      final range = StatsUtils.range(
        StatsPeriod.bulan,
        DateTime(2026, 12, 31),
      );
      expect(range.start, DateTime(2026, 12, 1));
      expect(range.endExclusive, DateTime(2027, 1, 1));
      expect(range.contains(DateTime(2026, 12, 31)), isTrue);
      expect(range.contains(DateTime(2027, 1, 1)), isFalse);
    });

    test('Tahun berjalan', () {
      final range = StatsUtils.range(
        StatsPeriod.tahun,
        DateTime(2026, 1, 1),
      );
      expect(range.start, DateTime(2026));
      expect(range.endExclusive, DateTime(2027));
    });
  });

  test('Diterima dari Piutang, Dibayar dari Hutang saya, abaikan soft delete', () {
    final range = StatsUtils.range(StatsPeriod.bulan, DateTime(2026, 12, 15));
    final items = [
      _item(id: 'a', payments: [
        _bayar('2026-12-10', id: 'p1'),
        _bayar('2026-12-11', id: 'p2', deletedAt: '2026-12-12T00:00:00.000Z'),
        _bayar('2026-11-30', id: 'p3'),
      ]),
      _item(id: 'b', arah: DebtDirection.hutangSaya, payments: [
        _bayar('2026-12-12', id: 'p4'),
      ]),
      _item(id: 'c', payments: [
        _bayar('2026-12-13', id: 'p5'),
      ], deletedAt: '2026-12-14T00:00:00.000Z'),
    ];
    final result = StatsUtils.hitungPembayaran(items, range);
    expect(result.diterima, 25000);
    expect(result.dibayar, 25000);
  });

  test('Sisa saat ini per arah', () {
    final result = StatsUtils.hitungSisa([
      _item(id: 'a', sisa: 40000),
      _item(id: 'b', arah: DebtDirection.hutangSaya, sisa: 10000),
      _item(id: 'c', sisa: 99999, deletedAt: 'x'),
    ]);
    expect(result.piutang, 40000);
    expect(result.hutang, 10000);
    expect(result.total, 50000);
  });

  test('Tepat waktu hanya catatan lunas dengan bayar terakhir di periode', () {
    final range = StatsUtils.range(StatsPeriod.bulan, DateTime(2026, 12, 15));
    final result = StatsUtils.hitungTepatWaktu([
      _item(id: 'tepat', jatuhTempo: '2026-12-20', payments: [
        _bayar('2026-12-18', id: 'p1'),
      ]),
      _item(id: 'telat', jatuhTempo: '2026-12-10', payments: [
        _bayar('2026-12-18', id: 'p2'),
      ]),
      _item(id: 'bulan-lalu', jatuhTempo: '2026-12-20', payments: [
        _bayar('2026-11-30', id: 'p3'),
      ]),
      _item(id: 'belum-lunas', status: DebtStatus.aktif, sisa: 1000, payments: [
        _bayar('2026-12-18', id: 'p4'),
      ]),
    ], range);
    expect(result.totalLunas, 2);
    expect(result.tepatWaktu, 1);
  });

  test('Paling lama belum lunas: maks 3, tanggal pinjam ascending', () {
    final result = StatsUtils.palingLamaBelumLunas([
      _item(id: 'c', status: DebtStatus.aktif, sisa: 1, tanggalPinjam: '2026-12-03'),
      _item(id: 'a', status: DebtStatus.aktif, sisa: 1, tanggalPinjam: '2026-12-01'),
      _item(id: 'lunas', sisa: 0, tanggalPinjam: '2026-11-01'),
      _item(id: 'hapus', status: DebtStatus.aktif, sisa: 1,
          tanggalPinjam: '2026-11-01', deletedAt: 'x'),
      _item(id: 'b', status: DebtStatus.aktif, sisa: 1, tanggalPinjam: '2026-12-02'),
      _item(id: 'd', status: DebtStatus.aktif, sisa: 1, tanggalPinjam: '2026-12-04'),
    ], limit: 3);
    expect(result.map((e) => e.debt.id).toList(), ['a', 'b', 'c']);
  });

  test('Pembayaran bertanggal mundur masuk periode tanggal bayar, bukan input', () {
    final minggu = StatsUtils.range(StatsPeriod.minggu, DateTime(2026, 12, 20));
    final bulan = StatsUtils.range(StatsPeriod.bulan, DateTime(2026, 12, 20));
    final items = [
      _item(id: 'piutang', payments: [
        _bayar('2026-12-18', id: 'p1'),
        _bayar('2026-11-30', id: 'p2'),
      ]),
      _item(id: 'hutang', arah: DebtDirection.hutangSaya, payments: [
        _bayar('2026-12-19', id: 'p3'),
        _bayar('2026-11-29', id: 'p4'),
      ]),
    ];
    final mingguResult = StatsUtils.hitungPembayaran(items, minggu);
    expect(mingguResult.diterima, 25000);
    expect(mingguResult.dibayar, 25000);
    final bulanResult = StatsUtils.hitungPembayaran(items, bulan);
    expect(bulanResult.diterima, 25000);
    expect(bulanResult.dibayar, 25000);
  });

  test('Lintas bulan: pembayaran bulan lalu tidak masuk bulan berjalan', () {
    final desember =
        StatsUtils.range(StatsPeriod.bulan, DateTime(2026, 12, 20));
    final november =
        StatsUtils.range(StatsPeriod.bulan, DateTime(2026, 11, 20));
    final items = [
      _item(id: 'a', payments: [_bayar('2026-11-30', id: 'p1')]),
      _item(id: 'b', payments: [_bayar('2026-12-01', id: 'p2')]),
    ];
    expect(StatsUtils.hitungPembayaran(items, desember).diterima, 25000);
    expect(StatsUtils.hitungPembayaran(items, november).diterima, 25000);
  });

  test('Tepat waktu memakai tanggal bayar terakhir yang mundur', () {
    final range = StatsUtils.range(StatsPeriod.bulan, DateTime(2026, 12, 20));
    final result = StatsUtils.hitungTepatWaktu([
      _item(id: 'tepat', jatuhTempo: '2026-12-20', payments: [
        _bayar('2026-12-18', id: 'p1'),
        _bayar('2026-11-30', id: 'p2'),
      ]),
      _item(id: 'telat', jatuhTempo: '2026-12-17', payments: [
        _bayar('2026-12-18', id: 'p3'),
      ]),
    ], range);
    expect(result.totalLunas, 2);
    expect(result.tepatWaktu, 1);
  });
}
