import 'package:firebase_auth/firebase_auth.dart';

class AuthErrorMapper {
  AuthErrorMapper._();

  static String message(Object error) {
    if (error is FirebaseAuthException) {
      switch (error.code) {
        case 'invalid-credential':
        case 'wrong-password':
        case 'user-not-found':
          return 'Email atau password salah.';
        case 'email-already-in-use':
          return 'Email ini sudah terdaftar.';
        case 'weak-password':
          return 'Password terlalu lemah. Gunakan minimal 8 karakter.';
        case 'invalid-email':
          return 'Format email tidak valid.';
        case 'network-request-failed':
          return 'Koneksi internet bermasalah. Coba lagi.';
        case 'too-many-requests':
          return 'Terlalu banyak percobaan. Coba lagi nanti.';
        case 'user-disabled':
          return 'Akun ini dinonaktifkan.';
        case 'requires-recent-login':
          return 'Sesi login sudah lama. Masuk kembali lalu coba lagi.';
        default:
          return 'Terjadi masalah. Coba lagi.';
      }
    }
    return 'Terjadi masalah. Coba lagi.';
  }

  static bool isNetworkError(Object error) {
    return error is FirebaseAuthException &&
        error.code == 'network-request-failed';
  }
}
