import 'package:flutter_test/flutter_test.dart';

import 'package:kasbon_mobile/core/utils/money_utils.dart';

void main() {
  group('MoneyUtils.formatRupiah', () {
    test('format nominal ribuan', () {
      expect(MoneyUtils.formatRupiah(15000), 'Rp 15.000');
    });

    test('format nominal jutaan', () {
      expect(MoneyUtils.formatRupiah(1250000), 'Rp 1.250.000');
    });

    test('format nol', () {
      expect(MoneyUtils.formatRupiah(0), 'Rp 0');
    });

    test('format nominal kecil tanpa pemisah', () {
      expect(MoneyUtils.formatRupiah(500), 'Rp 500');
    });
  });

  group('MoneyUtils.parseRupiah', () {
    test('parse dari format rupiah', () {
      expect(MoneyUtils.parseRupiah('Rp 1.250.000'), 1250000);
    });

    test('parse string kosong jadi 0', () {
      expect(MoneyUtils.parseRupiah(''), 0);
    });

    test('parse angka biasa', () {
      expect(MoneyUtils.parseRupiah('15000'), 15000);
    });
  });
}
