import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:kasbon_mobile/features/auth/data/auth_error_mapper.dart';
import 'package:kasbon_mobile/features/auth/validators/auth_validators.dart';

void main() {
  group('AuthValidators', () {
    test('email wajib dan format', () {
      expect(AuthValidators.email(''), 'Email wajib diisi.');
      expect(AuthValidators.email('salah'), 'Format email tidak valid.');
      expect(AuthValidators.email('a@b.com'), isNull);
    });

    test('password minimal 8', () {
      expect(AuthValidators.password(''), 'Password wajib diisi.');
      expect(
        AuthValidators.password('1234567'),
        'Password minimal 8 karakter.',
      );
      expect(AuthValidators.password('12345678'), isNull);
    });

    test('nama wajib dan max 100', () {
      expect(AuthValidators.nama(''), 'Nama wajib diisi.');
      expect(AuthValidators.nama('A'), isNull);
      expect(AuthValidators.nama('a' * 101), 'Nama maksimal 100 karakter.');
    });

    test('nomor WA opsional, dinormalisasi, max 20', () {
      expect(AuthValidators.nomorWa(''), isNull);
      expect(AuthValidators.nomorWa(' 0812-3456 789 '), isNull);
      expect(
        AuthValidators.normalizeOptionalNomorWa(' 0812-3456 789 '),
        '08123456789',
      );
      expect(
        AuthValidators.nomorWa('abc'),
        'Nomor WhatsApp hanya boleh berisi angka.',
      );
      expect(
        AuthValidators.nomorWa('123456789012345678901'),
        'Nomor WhatsApp maksimal 20 karakter.',
      );
    });

    test('namaUntukProfil pakai displayName lalu bagian depan email', () {
      expect(
        AuthValidators.namaUntukProfil(displayName: 'Budi', email: 'x@y.com'),
        'Budi',
      );
      expect(
        AuthValidators.namaUntukProfil(
          displayName: '  ',
          email: 'budi.santoso@gmail.com',
        ),
        'budi.santoso',
      );
      expect(
        AuthValidators.namaUntukProfil(displayName: null, email: ''),
        'Pengguna',
      );
    });
  });

  group('AuthErrorMapper', () {
    test('memetakan kode Firebase ke pesan Indonesia', () {
      expect(
        AuthErrorMapper.message(
          FirebaseAuthException(code: 'invalid-credential'),
        ),
        'Email atau password salah.',
      );
      expect(
        AuthErrorMapper.message(FirebaseAuthException(code: 'wrong-password')),
        'Email atau password salah.',
      );
      expect(
        AuthErrorMapper.message(
          FirebaseAuthException(code: 'email-already-in-use'),
        ),
        'Email ini sudah terdaftar.',
      );
      expect(
        AuthErrorMapper.message(FirebaseAuthException(code: 'weak-password')),
        'Password terlalu lemah. Gunakan minimal 8 karakter.',
      );
      expect(
        AuthErrorMapper.message(FirebaseAuthException(code: 'invalid-email')),
        'Format email tidak valid.',
      );
      expect(
        AuthErrorMapper.message(
          FirebaseAuthException(code: 'network-request-failed'),
        ),
        'Koneksi internet bermasalah. Coba lagi.',
      );
      expect(
        AuthErrorMapper.message(
          FirebaseAuthException(code: 'too-many-requests'),
        ),
        'Terlalu banyak percobaan. Coba lagi nanti.',
      );
      expect(
        AuthErrorMapper.message(FirebaseAuthException(code: 'user-disabled')),
        'Akun ini dinonaktifkan.',
      );
      expect(
        AuthErrorMapper.message(
          FirebaseAuthException(code: 'requires-recent-login'),
        ),
        'Sesi login sudah lama. Masuk kembali lalu coba lagi.',
      );
      expect(
        AuthErrorMapper.message(FirebaseAuthException(code: 'other')),
        'Terjadi masalah. Coba lagi.',
      );
      expect(
        AuthErrorMapper.message(Exception('x')),
        'Terjadi masalah. Coba lagi.',
      );
    });
  });
}
