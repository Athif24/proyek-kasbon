import 'package:flutter_test/flutter_test.dart';

import 'package:kasbon_mobile/core/services/whatsapp_api.dart';
import 'package:kasbon_mobile/models/debt.dart';
import 'package:kasbon_mobile/models/debt_with_payments.dart';
import 'package:kasbon_mobile/models/enums/debt_direction.dart';
import 'package:kasbon_mobile/models/enums/debt_status.dart';

void main() {
  DebtWithPayments item() => DebtWithPayments(
        debt: Debt(
          id: '1',
          arah: DebtDirection.piutang,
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

  test('template pesan memakai sisa dan tanggal bahasa Indonesia', () {
    expect(
      WhatsappUtils.buildPesanPengingat(item()),
      'Halo Budi, mengingatkan pinjaman sebesar Rp 100.000 yang jatuh '
      'tempo pada 20 Des 2026. Terima kasih.',
    );
  });
}
