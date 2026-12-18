/// Ringkasan angka yang ditampilkan di Beranda.
class HomeSummary {
  const HomeSummary({
    required this.totalPiutang,
    required this.totalHutang,
    required this.saldoBersih,
  });

  final int totalPiutang;
  final int totalHutang;
  final int saldoBersih;
}
