import 'package:flutter_test/flutter_test.dart';

import 'package:kasbon_mobile/core/services/whatsapp_api.dart';
import 'package:kasbon_mobile/core/utils/whatsapp_template_utils.dart';
import 'package:kasbon_mobile/models/debt.dart';
import 'package:kasbon_mobile/models/debt_with_payments.dart';
import 'package:kasbon_mobile/models/enums/debt_direction.dart';
import 'package:kasbon_mobile/models/enums/debt_status.dart';

void main() {
  DebtWithPayments item({DebtDirection arah = DebtDirection.piutang}) =>
      DebtWithPayments(
        debt: Debt(
          id: '1',
          arah: arah,
          nama: 'Budi',
          nomorWa: '081234567890',
          nominalTotal: 150000,
          tanggalPinjam: '2026-12-01',
          jatuhTempo: '2026-12-20',
          catatan: null,
          pengingatH3: true,
          pengingatH1: true,
          pengingatH0: true,
          createdAt: '',
          updatedAt: '',
          deletedAt: null,
          isDirty: true,
        ),
        payments: const [],
        totalBayar: 50000,
        sisa: 100000,
        status: DebtStatus.aktif,
        progres: 0.33,
      );

  test('tautan wa.me memakai nomor 62 dan pesan ter-encode', () {
    final uri = WhatsappUtils.buildUri(
      '0812-3456 7890',
      pesan: 'Halo Budi, sisa Rp 100.000.',
    );
    expect(uri.toString(), startsWith('https://wa.me/6281234567890?'));
    expect(uri.queryParameters['text'], 'Halo Budi, sisa Rp 100.000.');
    expect(uri.toString(), isNot(contains('Rp 100.000.')));
  });

  test('tanpa pesan tidak ada query text', () {
    final uri = WhatsappUtils.buildUri('+6281234567890');
    expect(uri.toString(), 'https://wa.me/6281234567890');
  });

  test('template bawaan piutang memakai sisa dan tanggal bahasa Indonesia', () {
    expect(
      WhatsappUtils.buildPesanPengingat(item()),
      'Halo Budi, mengingatkan pinjaman sebesar Rp 100.000 yang jatuh '
      'tempo pada 20 Des 2026. Terima kasih.',
    );
  });

  test('template kustom piutang/hutang dipakai dan placeholder tak dikenal dibiarkan',
      () {
    final piutang = WhatsappUtils.buildPesan(
      item(arah: DebtDirection.piutang),
      template: 'Tagih {nama} {nominal} {tanggal} {kode}',
    );
    expect(piutang, 'Tagih Budi Rp 100.000 20 Des 2026 {kode}');

    final hutang = WhatsappUtils.buildPesan(
      item(arah: DebtDirection.hutangSaya),
      template: 'Saya bayar {nama} {nominal} {tanggal} {x}',
    );
    expect(hutang, 'Saya bayar Budi Rp 100.000 20 Des 2026 {x}');
  });

  test('validasi template kosong dan maksimal 500 karakter', () {
    expect(WhatsappTemplateUtils.validate(''), 'Template tidak boleh kosong');
    expect(
      WhatsappTemplateUtils.validate('   '),
      'Template tidak boleh kosong',
    );
    expect(WhatsappTemplateUtils.validate('a' * 501),
        'Template maksimal 500 karakter');
    expect(WhatsappTemplateUtils.validate('Halo {nama}'), isNull);
  });
}
