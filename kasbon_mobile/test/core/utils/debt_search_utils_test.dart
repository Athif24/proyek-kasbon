import 'package:flutter_test/flutter_test.dart';

import 'package:kasbon_mobile/core/utils/debt_search_utils.dart';

class _Row {
  _Row(this.nama, this.nomorWa, this.catatan, {this.deleted = false});
  final String nama;
  final String? nomorWa;
  final String? catatan;
  final bool deleted;
}

void main() {
  group('DebtSearchUtils', () {
    final items = [
      _Row('Budi Santoso', '08123', 'pinjam modal'),
      _Row('Ani', '08999', null),
      _Row('Terhapus', '08111', 'rahasia', deleted: true),
      _Row('Caca', null, 'catatan khusus'),
    ];

    test('kueri kosong mengembalikan hanya yang tidak terhapus', () {
      final r = DebtSearchUtils.filter<_Row>(
        items: items,
        query: '',
        nama: (e) => e.nama,
        nomorWa: (e) => e.nomorWa,
        catatan: (e) => e.catatan,
        isDeleted: (e) => e.deleted,
      );
      expect(r.map((e) => e.nama), ['Budi Santoso', 'Ani', 'Caca']);
    });

    test('cari case-insensitive di nama', () {
      final r = DebtSearchUtils.filter<_Row>(
        items: items,
        query: 'budi',
        nama: (e) => e.nama,
        nomorWa: (e) => e.nomorWa,
        catatan: (e) => e.catatan,
        isDeleted: (e) => e.deleted,
      );
      expect(r.single.nama, 'Budi Santoso');
    });

    test('cari di nomor WA dan catatan', () {
      final byPhone = DebtSearchUtils.filter<_Row>(
        items: items,
        query: '8999',
        nama: (e) => e.nama,
        nomorWa: (e) => e.nomorWa,
        catatan: (e) => e.catatan,
        isDeleted: (e) => e.deleted,
      );
      expect(byPhone.single.nama, 'Ani');

      final byNote = DebtSearchUtils.filter<_Row>(
        items: items,
        query: 'KHUSUS',
        nama: (e) => e.nama,
        nomorWa: (e) => e.nomorWa,
        catatan: (e) => e.catatan,
        isDeleted: (e) => e.deleted,
      );
      expect(byNote.single.nama, 'Caca');
    });

    test('tidak mengembalikan catatan terhapus meski cocok', () {
      final r = DebtSearchUtils.filter<_Row>(
        items: items,
        query: 'rahasia',
        nama: (e) => e.nama,
        nomorWa: (e) => e.nomorWa,
        catatan: (e) => e.catatan,
        isDeleted: (e) => e.deleted,
      );
      expect(r, isEmpty);
    });
  });
}
