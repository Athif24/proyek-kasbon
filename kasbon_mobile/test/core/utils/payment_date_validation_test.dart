import 'package:flutter_test/flutter_test.dart';

import 'package:kasbon_mobile/features/debts/providers/payment_provider.dart';

void main() {
  final today = DateTime(2026, 12, 20, 23, 59);
  final pinjam = DateTime(2026, 12, 10, 7, 30);

  String? validasi(DateTime tanggal) =>
      PaymentActionNotifier.validasiTanggal(
        tanggal: tanggal,
        tanggalPinjam: pinjam,
        today: today,
      );

  test('tanggal pinjam, di antaranya, dan hari ini diterima', () {
    expect(validasi(DateTime(2026, 12, 10)), isNull);
    expect(validasi(DateTime(2026, 12, 15, 20, 10)), isNull);
    expect(validasi(DateTime(2026, 12, 20, 0, 5)), isNull);
  });

  test('sebelum tanggal pinjam ditolak', () {
    expect(
      validasi(DateTime(2026, 12, 9, 23, 59)),
      'Tanggal tidak boleh sebelum tanggal pinjam',
    );
  });

  test('setelah hari ini ditolak', () {
    expect(
      validasi(DateTime(2026, 12, 21)),
      'Tanggal tidak boleh melebihi hari ini',
    );
  });
}
