import 'package:flutter_test/flutter_test.dart';

import 'package:kasbon_mobile/core/export/export_rows.dart';
import 'package:kasbon_mobile/core/export/report_exporter.dart';
import 'package:kasbon_mobile/models/debt.dart';
import 'package:kasbon_mobile/models/debt_with_payments.dart';
import 'package:kasbon_mobile/models/enums/debt_direction.dart';
import 'package:kasbon_mobile/models/enums/debt_status.dart';
import 'package:kasbon_mobile/models/payment.dart';

DebtWithPayments _item({
  required String id,
  DebtDirection arah = DebtDirection.piutang,
  String nama = 'Budi',
  String jatuhTempo = '2026-12-20',
  int nominal = 100000,
  int totalBayar = 0,
  DebtStatus status = DebtStatus.aktif,
  String? deletedAt,
}) {
  final sisa = nominal - totalBayar;
  return DebtWithPayments(
    debt: Debt(
      id: id,
      arah: arah,
      nama: nama,
      nomorWa: null,
      nominalTotal: nominal,
      tanggalPinjam: '2026-12-01',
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
    payments: totalBayar == 0
        ? const <Payment>[]
        : [
            Payment(
              id: 'p-$id',
              debtId: id,
              nominal: totalBayar,
              tanggal: '2026-12-18',
              createdAt: '2026-12-18T00:00:00.000Z',
              updatedAt: '2026-12-18T00:00:00.000Z',
              deletedAt: null,
              isDirty: false,
            ),
          ],
    totalBayar: totalBayar,
    sisa: sisa,
    status: status,
    progres: 0,
  );
}

final _today = DateTime(2026, 12, 19);

void main() {
  final items = [
    _item(id: 'p1', nominal: 100000, totalBayar: 25000),
    _item(id: 'p2', nama: 'Sari', jatuhTempo: '2026-11-05', nominal: 50000,
        totalBayar: 50000, status: DebtStatus.lunas),
    _item(id: 'h1', arah: DebtDirection.hutangSaya, nama: 'Andi',
        nominal: 80000, totalBayar: 30000),
    _item(id: 'hapus', nominal: 999999, deletedAt: '2026-12-18T00:00:00.000Z'),
  ];

  test('Semua: dua bagian, abaikan soft delete, ada baris total', () {
    final sections = ExportRows.build(
      items: items,
      filter: ExportFilter.semua,
      todayJakarta: _today,
    );
    expect(sections.map((e) => e.judul).toList(), ['Piutang', 'Hutang saya']);
    expect(sections.first.rows.length, 2);
    expect(sections.last.rows.length, 1);
    expect(sections.first.total, 150000);
    expect(sections.first.terbayar, 75000);
    expect(sections.first.sisa, 75000);
    expect(sections.first.barisTotal.nama, 'Total');
    expect(ExportRows.headers, [
      'Nama', 'Tanggal pinjam', 'Jatuh tempo', 'Total', 'Terbayar', 'Sisa', 'Status',
    ]);
  });

  test('Belum lunas hanya sisa > 0', () {
    final sections = ExportRows.build(
      items: items,
      filter: ExportFilter.belumLunas,
      todayJakarta: _today,
    );
    expect(sections.first.rows.map((e) => e.nama).toList(), ['Budi']);
    expect(sections.last.rows.map((e) => e.nama).toList(), ['Andi']);
  });

  test('Bulan ini berdasarkan jatuh tempo', () {
    final sections = ExportRows.build(
      items: items,
      filter: ExportFilter.bulanIni,
      todayJakarta: _today,
    );
    expect(sections.first.rows.map((e) => e.nama).toList(), ['Budi']);
    expect(sections.last.rows.map((e) => e.nama).toList(), ['Andi']);
  });

  test('Nominal berupa int di sel, status memakai label Indonesia', () {
    final row = ExportRows.build(
      items: items,
      filter: ExportFilter.semua,
      todayJakarta: _today,
    ).first.rows.firstWhere((e) => e.nama == 'Budi');
    expect(row.cells[3], isA<int>());
    expect(row.cells[4], isA<int>());
    expect(row.cells[5], isA<int>());
    expect(row.status, 'Aktif');
  });

  test('Nama berkas laporan memakai waktu Asia/Jakarta', () {
    expect(
      ReportExporter.fileName(ReportFormat.pdf, nowJakarta: DateTime(2026, 12, 19, 23, 30)),
      'kasbon-laporan-20261219.pdf',
    );
    expect(
      ReportExporter.fileName(ReportFormat.xlsx, nowJakarta: DateTime(2026, 12, 19, 23, 30)),
      'kasbon-laporan-20261219.xlsx',
    );
  });
}
