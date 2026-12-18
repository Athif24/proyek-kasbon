class MoneyUtils {
  MoneyUtils._();

  static String formatRupiah(int amount) {
    final isNegative = amount < 0;
    final digits = amount.abs().toString();
    final buffer = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      final positionFromEnd = digits.length - i;
      buffer.write(digits[i]);
      if (positionFromEnd > 1 && positionFromEnd % 3 == 1) {
        buffer.write('.');
      }
    }
    final prefix = isNegative ? '-Rp ' : 'Rp ';
    return '$prefix$buffer';
  }

  static int parseRupiah(String value) {
    final cleaned = value.replaceAll(RegExp(r'[^0-9-]'), '');
    if (cleaned.isEmpty || cleaned == '-') {
      return 0;
    }
    return int.tryParse(cleaned) ?? 0;
  }
}
