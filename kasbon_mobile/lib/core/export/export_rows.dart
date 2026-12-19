import '../../models/debt_with_payments.dart';
import '../../models/enums/debt_direction.dart';
import '../utils/debt_status_utils.dart';

enum ExportFilter { semua, belumLunas, bulanIni }

class ExportRow {
  const ExportRow({
    required this.nama,
    required this.tanggalPinjam,
    required this.jatuhTempo,
    required this.total,
    required this.terbayar,
    required this.sisa,
    required this.status,
  });

  final String nama;
  final String tanggalPinjam;
  final String jatuhTempo;
  final int total;
  final int terbayar;
  final int sisa;
  final String status;

  /// Kolom sesuai permintaan; nominal dikembalikan sebagai int untuk Excel.
  List<Object> get cells => [
        nama,
        tanggalPinjam,
        jatuhTempo,
        total,
        terbayar,
        sisa,
        status,
      ];
}

class ExportSection {
  const ExportSection({required this.judul, required this.rows});

  final String judul;
  final List<ExportRow> rows;

  int get total => rows.fold(0, (sum, row) => sum + row.total);
  int get terbayar => rows.fold(0, (sum, row) => sum + row.terbayar);
  int get sisa => rows.fold(0, (sum, row) => sum + row.sisa);

  /// Baris total yang ditambahkan di bawah tiap bagian/lembar.
  ExportRow get barisTotal => ExportRow(
        nama: 'Total',
        tanggalPinjam: '',
        jatuhTempo: '',
        total: total,
        terbayar: terbayar,
        sisa: sisa,
        status: '',
      );
}

/// Semua baris laporan dihitung murni, tanpa akses DB dan tanpa widget.
class ExportRows {
  ExportRows._();

  static const List<String> headers = [
    'Nama',
    'Tanggal pinjam',
    'Jatuh tempo',
    'Total',
    'Terbayar',
    'Sisa',
    'Status',
  ];

  static List<ExportSection> build({
    required List<DebtWithPayments> items,
    required ExportFilter filter,
    required DateTime todayJakarta,
  }) {
    final tersaring = items.where((item) {
      if (item.debt.deletedAt != null) return false;
      switch (filter) {
        case ExportFilter.semua:
          return true;
        case ExportFilter.belumLunas:
          return item.sisa > 0;
        case ExportFilter.bulanIni:
          final jatuhTempo = DateTime.parse(item.debt.jatuhTempo);
          return jatuhTempo.year == todayJakarta.year &&
              jatuhTempo.month == todayJakarta.month;
      }
    }).toList();

    tersaring.sort((a, b) =>
        a.debt.jatuhTempo.compareTo(b.debt.jatuhTempo));

    return [
      for (final arah in [
        DebtDirection.piutang,
        DebtDirection.hutangSaya,
      ])
        ExportSection(
          judul: arah.label,
          rows: [
            for (final item in tersaring.where((e) => e.debt.arah == arah))
              ExportRow(
                nama: item.debt.nama,
                tanggalPinjam: item.debt.tanggalPinjam,
                jatuhTempo: item.debt.jatuhTempo,
                total: item.debt.nominalTotal,
                terbayar: item.totalBayar,
                sisa: item.sisa,
                status: DebtStatusUtils.hitungStatusDariIso(
                  sisa: item.sisa,
                  jatuhTempoIso: item.debt.jatuhTempo,
                  today: todayJakarta,
                ).label,
              ),
          ],
        ),
    ];
  }
}
