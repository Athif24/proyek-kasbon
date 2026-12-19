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

  /// Format tampilan tanggal Indonesia singkat, contoh: 18 Des 2026.
  static String formatDisplayDate(DateTime date) {
    const months = [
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
    final monthName = months[date.month - 1];
    return '${date.day} $monthName ${date.year}';
  }

  /// Format ISO date string ke tampilan Indonesia.
  static String formatIsoDateDisplay(String isoDate) {
    return formatDisplayDate(parseIsoDate(isoDate));
  }

  /// Format ISO UTC (waktu cadangan) ke jam Asia/Jakarta.
  static String formatIsoUtcDisplayWib(String isoUtc) {
    final parsed = DateTime.parse(isoUtc).toUtc();
    final wib = parsed.add(const Duration(hours: jakartaOffsetHours));
    final d = wib.day.toString().padLeft(2, '0');
    final m = wib.month.toString().padLeft(2, '0');
    final y = wib.year.toString();
    final h = wib.hour.toString().padLeft(2, '0');
    final min = wib.minute.toString().padLeft(2, '0');
    return '$d/$m/$y $h.$min WIB';
  }
}
