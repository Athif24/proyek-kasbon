class WhatsappTemplateUtils {
  WhatsappTemplateUtils._();

  static const int maxLength = 500;

  /// Mengganti placeholder yang dikenal. Placeholder tak dikenal dibiarkan.
  static String render(
    String template, {
    required String nama,
    required String nominal,
    required String tanggal,
  }) {
    return template
        .replaceAll('{nama}', nama)
        .replaceAll('{nominal}', nominal)
        .replaceAll('{tanggal}', tanggal);
  }

  static String? validate(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return 'Template tidak boleh kosong';
    if (trimmed.length > maxLength) {
      return 'Template maksimal $maxLength karakter';
    }
    return null;
  }
}
