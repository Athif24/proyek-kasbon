import 'package:flutter_test/flutter_test.dart';

import 'package:kasbon_mobile/core/utils/debt_status_utils.dart';
import 'package:kasbon_mobile/models/enums/debt_status.dart';

void main() {
  group('DebtStatusUtils.hitungSisa', () {
    test('mengembalikan sisa positif', () {
      expect(DebtStatusUtils.hitungSisa(nominalTotal: 100000, totalBayar: 25000), 75000);
    });

    test('mengembalikan 0 saat lunas', () {
      expect(DebtStatusUtils.hitungSisa(nominalTotal: 100000, totalBayar: 100000), 0);
    });

    test('tidak mengembalikan nilai negatif saat bayar berlebih', () {
      expect(DebtStatusUtils.hitungSisa(nominalTotal: 100000, totalBayar: 150000), 0);
    });
  });

  group('DebtStatusUtils.hitungStatus', () {
    test('Lunas saat sisa 0', () {
      final status = DebtStatusUtils.hitungStatus(
        sisa: 0,
        jatuhTempo: DateTime(2026, 1, 1),
        today: DateTime(2026, 12, 18),
      );
      expect(status, DebtStatus.lunas);
    });

    test('Aktif saat sisa > 0 dan belum jatuh tempo', () {
      final status = DebtStatusUtils.hitungStatus(
        sisa: 50000,
        jatuhTempo: DateTime(2026, 12, 20),
        today: DateTime(2026, 12, 18),
      );
      expect(status, DebtStatus.aktif);
    });

    test('Aktif saat jatuh tempo hari ini (belum terlambat)', () {
      final status = DebtStatusUtils.hitungStatus(
        sisa: 50000,
        jatuhTempo: DateTime(2026, 12, 18),
        today: DateTime(2026, 12, 18),
      );
      expect(status, DebtStatus.aktif);
    });

    test('Terlambat saat sisa > 0 dan lewat jatuh tempo', () {
      final status = DebtStatusUtils.hitungStatus(
        sisa: 50000,
        jatuhTempo: DateTime(2026, 12, 17),
        today: DateTime(2026, 12, 18),
      );
      expect(status, DebtStatus.terlambat);
    });
  });
}
