class DebtSearchUtils {
  DebtSearchUtils._();

  /// Filter item tidak terhapus berdasarkan kueri (nama/nomor WA/catatan).
  /// Case-insensitive. Jika kueri kosong, kembalikan semua yang tidak terhapus.
  static List<T> filter<T>({
    required List<T> items,
    required String query,
    required String Function(T) nama,
    required String? Function(T) nomorWa,
    required String? Function(T) catatan,
    bool Function(T)? isDeleted,
  }) {
    final q = query.trim().toLowerCase();
    final aktif = items.where((e) => !(isDeleted?.call(e) ?? false)).toList();
    if (q.isEmpty) return aktif;
    return aktif.where((e) {
      final fields = <String?>[nama(e), nomorWa(e), catatan(e)];
      return fields.any((f) => (f ?? '').toLowerCase().contains(q));
    }).toList();
  }
}
