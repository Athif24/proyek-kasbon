import 'dart:io';
import 'dart:typed_data';

import 'package:excel/excel.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../utils/date_utils.dart';
import '../utils/money_utils.dart';
import 'export_rows.dart';

enum ReportFormat { pdf, xlsx }

/// Membuat berkas laporan di direktori sementara aplikasi.
/// Tidak memuat font dari aset: PDF memakai font bawaan paket pdf.
class ReportExporter {
  ReportExporter._();

  static String fileName(ReportFormat format, {DateTime? nowJakarta}) {
    final now = nowJakarta ?? DateUtilsApp.nowJakarta();
    final y = now.year.toString().padLeft(4, '0');
    final m = now.month.toString().padLeft(2, '0');
    final d = now.day.toString().padLeft(2, '0');
    final ext = switch (format) {
      ReportFormat.pdf => 'pdf',
      ReportFormat.xlsx => 'xlsx',
    };
    return 'kasbon-laporan-$y$m$d.$ext';
  }

  static Future<File> build(
    List<ExportSection> sections,
    ReportFormat format, {
    String? fileName,
  }) async {
    final bytes = switch (format) {
      ReportFormat.pdf => await _pdf(sections),
      ReportFormat.xlsx => _xlsx(sections),
    };
    final dir = await getTemporaryDirectory();
    final file = File(p.join(dir.path, fileName ?? ReportExporter.fileName(format)));
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }

  static Future<Uint8List> _pdf(List<ExportSection> sections) async {
    final document = pw.Document();
    document.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        build: (context) => [
          pw.Text(
            'Laporan Kasbon',
            style: pw.TextStyle(
              font: pw.Font.helveticaBold(),
              fontSize: 18,
            ),
          ),
          pw.SizedBox(height: 4),
          pw.Text(
            'Dicetak ${DateUtilsApp.formatDisplayDate(DateUtilsApp.todayJakarta())} WIB',
            style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
          ),
          pw.SizedBox(height: 16),
          for (final section in sections) ...[
            pw.Text(
              section.judul,
              style: pw.TextStyle(font: pw.Font.helveticaBold(), fontSize: 13),
            ),
            pw.SizedBox(height: 6),
            pw.Table(
              border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
              children: [
                pw.TableRow(
                  decoration: const pw.BoxDecoration(color: PdfColors.grey200),
                  children: [
                    for (final header in ExportRows.headers)
                      pw.Padding(
                        padding: const pw.EdgeInsets.all(4),
                        child: pw.Text(
                          header,
                          style: pw.TextStyle(
                            font: pw.Font.helveticaBold(),
                            fontSize: 8,
                          ),
                        ),
                      ),
                  ],
                ),
                for (final row in [...section.rows, section.barisTotal])
                  pw.TableRow(
                    children: [
                      for (final cell in _pdfCells(row))
                        pw.Padding(
                          padding: const pw.EdgeInsets.all(4),
                          child: pw.Text(
                            cell,
                            style: const pw.TextStyle(fontSize: 8),
                          ),
                        ),
                    ],
                  ),
              ],
            ),
            pw.SizedBox(height: 20),
          ],
        ],
      ),
    );
    return document.save();
  }

  static List<String> _pdfCells(ExportRow row) => [
        row.nama,
        row.tanggalPinjam,
        row.jatuhTempo,
        MoneyUtils.formatRupiah(row.total),
        MoneyUtils.formatRupiah(row.terbayar),
        MoneyUtils.formatRupiah(row.sisa),
        row.status,
      ];

  static Uint8List _xlsx(List<ExportSection> sections) {
    final excel = Excel.createExcel();
    final defaultSheet = excel.getDefaultSheet();

    for (final section in sections) {
      final sheet = excel[section.judul];
      sheet.appendRow([
        for (final header in ExportRows.headers) TextCellValue(header),
      ]);
      for (final row in section.rows) {
        sheet.appendRow(_excelCells(row));
      }
      sheet.appendRow(_excelCells(section.barisTotal));
    }

    if (defaultSheet != null &&
        !sections.any((s) => s.judul == defaultSheet)) {
      excel.delete(defaultSheet);
    }

    final encoded = excel.encode();
    if (encoded == null) {
      throw StateError('Gagal membuat berkas Excel');
    }
    return Uint8List.fromList(encoded);
  }

  static List<CellValue?> _excelCells(ExportRow row) => [
        TextCellValue(row.nama),
        TextCellValue(row.tanggalPinjam),
        TextCellValue(row.jatuhTempo),
        IntCellValue(row.total),
        IntCellValue(row.terbayar),
        IntCellValue(row.sisa),
        TextCellValue(row.status),
      ];
}
