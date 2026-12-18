class PhoneUtils {
  PhoneUtils._();

  /// Normalisasi nomor telepon Indonesia ke format 62...
  /// Contoh: 0812-3456-7890 -> 6281234567890
  static String normalizeTo62(String input) {
    var digits = input.replaceAll(RegExp(r'[^0-9+]'), '');
    if (digits.isEmpty) return '';

    if (digits.startsWith('+')) {
      digits = digits.substring(1);
    }

    if (digits.startsWith('0')) {
      digits = '62${digits.substring(1)}';
    } else if (digits.startsWith('8')) {
      digits = '62$digits';
    } else if (digits.startsWith('62')) {
      // sudah format 62, biarkan
    }

    return digits;
  }
}
