import 'package:flutter_test/flutter_test.dart';

import 'package:kasbon_mobile/core/utils/phone_utils.dart';

void main() {
  group('PhoneUtils.normalizeTo62', () {
    test('mengubah 08xx menjadi 62xx', () {
      expect(PhoneUtils.normalizeTo62('081234567890'), '6281234567890');
    });

    test('menghapus karakter non-angka dan tetap normalisasi', () {
      expect(PhoneUtils.normalizeTo62('0812-3456-7890'), '6281234567890');
    });

    test('menghapus spasi dan tanda hubung', () {
      expect(PhoneUtils.normalizeTo62('0812 3456-7890'), '6281234567890');
    });

    test('mengubah +62 menjadi 62', () {
      expect(PhoneUtils.normalizeTo62('+6281234567890'), '6281234567890');
    });

    test('mengubah 8xx menjadi 62xx', () {
      expect(PhoneUtils.normalizeTo62('81234567890'), '6281234567890');
    });

    test('membiarkan nomor 62 tetap', () {
      expect(PhoneUtils.normalizeTo62('6281234567890'), '6281234567890');
    });

    test('string kosong menghasilkan kosong', () {
      expect(PhoneUtils.normalizeTo62(''), '');
    });
  });
}
