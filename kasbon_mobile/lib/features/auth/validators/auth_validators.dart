class AuthValidators {
  AuthValidators._();

  static final _emailRe = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  static String? email(String? value) {
    final v = (value ?? '').trim();
    if (v.isEmpty) return 'Email wajib diisi.';
    if (!_emailRe.hasMatch(v)) return 'Format email tidak valid.';
    return null;
  }

  static String? password(String? value) {
    final v = value ?? '';
    if (v.isEmpty) return 'Password wajib diisi.';
    if (v.length < 8) return 'Password minimal 8 karakter.';
    return null;
  }

  static String? nama(String? value) {
    final v = (value ?? '').trim();
    if (v.isEmpty) return 'Nama wajib diisi.';
    if (v.length > 100) return 'Nama maksimal 100 karakter.';
    return null;
  }

  /// Nomor WA opsional. Jika diisi: trim, hanya digit/+/spasi/tanda hubung,
  /// panjang hasil normalisasi <= 20 (sesuai backend). Kosong -> null.
  static String? nomorWa(String? value) {
    final v = (value ?? '').trim();
    if (v.isEmpty) return null;
    final normalized = normalizeNomorWa(v);
    if (normalized.isEmpty) return 'Nomor WhatsApp tidak valid.';
    if (normalized.length > 20) return 'Nomor WhatsApp maksimal 20 karakter.';
    if (!RegExp(r'^[0-9+]+$').hasMatch(normalized)) {
      return 'Nomor WhatsApp hanya boleh berisi angka.';
    }
    return null;
  }

  static String normalizeNomorWa(String value) {
    return value.trim().replaceAll(RegExp(r'[\s\-()]'), '');
  }

  /// Nama untuk profil server: displayName jika ada, kalau kosong bagian depan email.
  static String namaUntukProfil({String? displayName, String? email}) {
    final name = (displayName ?? '').trim();
    if (name.isNotEmpty) {
      return name.length > 100 ? name.substring(0, 100) : name;
    }
    final mail = (email ?? '').trim();
    final at = mail.indexOf('@');
    final local = at > 0 ? mail.substring(0, at) : mail;
    final fallback = local.isNotEmpty ? local : 'Pengguna';
    return fallback.length > 100 ? fallback.substring(0, 100) : fallback;
  }

  static String? normalizeOptionalNomorWa(String? value) {
    final v = (value ?? '').trim();
    if (v.isEmpty) return null;
    return normalizeNomorWa(v);
  }
}
