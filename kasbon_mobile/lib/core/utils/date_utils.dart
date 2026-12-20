class DateUtilsApp {
  DateUtilsApp._();

  static const int jakartaOffsetHours = 7;

  /// Mengembalikan waktu "sekarang" di zona Asia/Jakarta (UTC+7).
  static DateTime nowJakarta() {
    final utcNow = DateTime.now().toUtc();
    return utcNow.add(const Duration(hours: jakartaOffsetHours));
  }

  /// Mengembalikan tanggal hari ini (jam 00:00) di zona Asia/Jakarta.
  static DateTime todayJakarta() {
    final now = nowJakarta();
    return DateTime(now.year, now.month, now.day);
  }

  /// Parse string ISO date (yyyy-MM-dd) menjadi DateTime lokal tanggal saja.
  static DateTime parseIsoDate(String isoDate) {
    final parsed = DateTime.parse(isoDate);
    return DateTime(parsed.year, parsed.month, parsed.day);
  }

  /// Format DateTime ke ISO date (yyyy-MM-dd).
  static String toIsoDate(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  static const List<String> _bulanSingkat = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ];

  /// Format tampilan tanggal Indonesia singkat, contoh: 18 Des 2026.
  static String formatDisplayDate(DateTime date) {
    return '${date.day} ${_bulanSingkat[date.month - 1]} ${date.year}';
  }

  /// Format `d MMM`, dengan tahun hanya bila bukan tahun berjalan.
  static String formatIsoDateShort(String isoDate, {DateTime? today}) {
    final date = parseIsoDate(isoDate);
    final dasar = '${date.day} ${_bulanSingkat[date.month - 1]}';
    final tahunSekarang = (today ?? todayJakarta()).year;
    return date.year == tahunSekarang ? dasar : '$dasar ${date.year}';
  }

  /// Format ISO date string ke tampilan Indonesia.
  static String formatIsoDateDisplay(String isoDate) {
    return formatDisplayDate(parseIsoDate(isoDate));
  }

  /// Format ISO UTC (waktu cadangan) ke tampilan Indonesia Asia/Jakarta.
  /// Contoh: 19 Des 2026, 14.05 WIB.
  static String formatIsoUtcDisplayWib(String isoUtc) {
    final parsed = DateTime.parse(isoUtc).toUtc();
    final wib = parsed.add(const Duration(hours: jakartaOffsetHours));
    final h = wib.hour.toString().padLeft(2, '0');
    final min = wib.minute.toString().padLeft(2, '0');
    return '${formatDisplayDate(wib)}, $h.$min WIB';
  }
}
